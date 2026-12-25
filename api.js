const fs = require('fs'), path = require('path'), crypto = require('crypto');
const { rand, sha, limited, ip, json, readBody } = require('./util');
const sendOtp = require('./mail');
const UP = path.join(__dirname, 'uploads');
fs.mkdirSync(UP, { recursive: true });

const MEDIA = /^\/media\/[a-f0-9]{32}\.(jpg|png|webp|m4a)$/;
const str = (v, max) => String(v ?? '').trim().slice(0, max);
const media = v => (typeof v === 'string' && MEDIA.test(v) ? v : '');
const fail = (msg, code = 400) => { throw Object.assign(new Error(msg), { code }); };

function sniff(b) {
  if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return 'jpg';
  if (b.slice(0, 4).toString('hex') === '89504e47') return 'png';
  if (b.slice(0, 4).toString() === 'RIFF' && b.slice(8, 12).toString() === 'WEBP') return 'webp';
  if (b.slice(4, 8).toString() === 'ftyp') return 'm4a';
  return null;
}

module.exports = db => {
  const D = db.data;
  const WAIT = [60, 300, 600, 3600, 86400]; // jeda kirim ulang kode (detik)
  const waitLeft = o => (o ? Math.max(0, Math.ceil((o.nextAt - Date.now()) / 1000)) : 0);
  const regs = new Map(), versions = new Map(), waiting = new Map();

  // beri tahu aplikasi yang sedang menunggu (long polling)
  function ping(ids) {
    for (const id of ids) {
      versions.set(id, (versions.get(id) || Date.now()) + 1);
      for (const done of waiting.get(id) || []) done();
      waiting.delete(id);
    }
  }
  const userByName = n => [...D.users.values()].find(u => u.username === n);
  const roomByName = n => [...D.chats.values()].find(c => c.username === n);
  const userByEmail = e => [...D.users.values()].find(u => u.email === e);

  const card = u => u ? { id: u.id, name: u.name, username: u.username, photo: u.photo, bio: u.bio,
    gender: u.gender === 'rahasia' ? '' : u.gender, age: u.hideAge ? 0 : u.age, online: Date.now() - (u.seen || 0) < 60000, seen: u.seen || 0 }
    : { id: '', name: 'Akun terhapus', username: '', photo: '', bio: '', gender: '', age: 0, online: false, seen: 0 };
  const mine = u => ({ ...card(u), email: u.email, gender: u.gender, age: u.age, hideAge: !!u.hideAge, blocked: u.blocked });

  const blockedEither = (a, b) => a.blocked.includes(b.id) || b.blocked.includes(a.id);
  const chatView = (c, me) => {
    const other = c.type === 'dm' ? D.users.get(c.members.find(i => i !== me.id)) : null;
    const msgs = c.last ? D.messages.get(c.last) : null;
    const read = (c.read || {})[me.id] || 0;
    let unread = 0;
    if (c.members.includes(me.id)) for (const m of D.messages.values()) if (m.chat === c.id && m.at > read && m.from !== me.id) unread++;
    return {
      id: c.id, type: c.type, name: c.type === 'dm' ? card(other).name : c.name,
      photo: c.type === 'dm' ? card(other).photo : c.photo, about: c.about || '', username: c.type === 'dm' ? card(other).username : c.username || '', public: !!c.public,
      user: c.type === 'dm' ? card(other) : null, owner: c.owner || '', members: c.members.length,
      joined: c.members.includes(me.id), canPost: c.members.includes(me.id) && ((c.type !== 'channel' && !c.locked) || c.owner === me.id), locked: !!c.locked,
      last: msgs ? preview(msgs) : '', lastAt: c.lastAt || c.created, unread,
      otherRead: c.type === 'dm' && other ? (c.read || {})[other.id] || 0 : 0
    };
  };
  const preview = m => m.type === 'image' ? '📷 Foto' : m.type === 'voice' ? '🎤 Pesan suara' : m.text.slice(0, 80);
  const msgView = m => ({ ...m, sender: card(D.users.get(m.from)) });
  const postView = (p, me) => ({
    id: p.id, text: p.text, photo: p.photo, category: p.category, price: p.price, sold: !!p.sold, at: p.at,
    user: card(D.users.get(p.from)), mine: p.from === me.id, likes: p.likes.length, saved: (me.saved || []).includes(p.id), liked: p.likes.includes(me.id),
    comments: p.comments.length
  });

  function chatFor(id, me, needMember = true) {
    const c = D.chats.get(id);
    if (!c) fail('Chat tidak ditemukan', 404);
    const member = c.members.includes(me.id);
    if (!member && (needMember || !c.public)) fail('Kamu bukan anggota', 403);
    return c;
  }
  function removeMessage(m) {
    db.del('messages', m.id);
    const c = D.chats.get(m.chat);
    if (c && c.last === m.id) {
      const prev = [...D.messages.values()].filter(x => x.chat === c.id).sort((a, b) => b.at - a.at)[0];
      c.last = prev ? prev.id : ''; db.put('chats', c.id, c);
    }
  }
  function deleteChat(c) {
    for (const m of [...D.messages.values()]) if (m.chat === c.id) db.del('messages', m.id);
    db.del('chats', c.id);
    ping(c.members);
  }
  function deleteUser(u) {
    for (const [k, s] of [...D.sessions]) if (s.user === u.id) db.del('sessions', k);
    for (const p of [...D.posts.values()]) if (p.from === u.id) db.del('posts', p.id);
    for (const c of [...D.chats.values()]) {
      if (!c.members.includes(u.id)) continue;
      if (c.type === 'dm' || c.owner === u.id) deleteChat(c);
      else { c.members = c.members.filter(i => i !== u.id); db.put('chats', c.id, c); }
    }
    for (const s of [...D.stories.values()]) if (s.from === u.id) db.del('stories', s.id);
    for (const o of D.users.values()) if ((o.following || []).includes(u.id)) { o.following = o.following.filter(i => i !== u.id); db.put('users', o.id, o); }
    db.del('users', u.id);
  }
  function newSession(u) {
    const token = rand(32);
    db.put('sessions', sha(token), { user: u.id, at: Date.now() });
    return token;
  }

  async function handle(req, res) {
    const url = new URL(req.url, 'http://x');
    const p = url.pathname.slice(4), q = url.searchParams, post = req.method === 'POST';
    const body = async () => {
      const raw = await readBody(req, 40000);
      try { return JSON.parse(raw.toString() || '{}') || {}; } catch { fail('Permintaan tidak valid'); }
    };
    const token = (req.headers.authorization || '').replace(/^Bearer /, '');

    // ---------- masuk pakai email + OTP ----------
    const mail = v => {
      const e = str(v, 100).toLowerCase();
      if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(e)) fail('Email tidak valid');
      return e;
    };
    if (post && p === '/auth/status') return json(res, { wait: waitLeft(D.otps.get(mail((await body()).email))) });
    if (post && p === '/auth/otp') {
      const email = mail((await body()).email);
      let old = D.otps.get(email);
      // sehari penuh tidak minta kode: jeda kembali dari 1 menit
      if (old && Date.now() > old.nextAt + 86400000) old = undefined;
      if (waitLeft(old)) return json(res, { sent: false, wait: waitLeft(old) });
      if (limited('otpip' + ip(req), 10, 600000) || limited('otpall', 200, 3600000))
        fail('Terlalu banyak permintaan kode, coba lagi nanti', 429);
      const code = String(crypto.randomInt(100000, 1000000)), sends = (old?.sends || 0) + 1;
      const wait = WAIT[Math.min(sends, WAIT.length) - 1];
      db.put('otps', email, { code: sha(code), until: Date.now() + 600000, tries: 0, sends, nextAt: Date.now() + wait * 1000 });
      try { await sendOtp(email, code); }
      catch (e) {
        console.error('Email gagal:', e.message);
        if (old) db.put('otps', email, old); else db.del('otps', email);
        fail('Kode gagal dikirim, coba lagi', 502);
      }
      return json(res, { sent: true, wait });
    }
    if (post && p === '/auth/verify') {
      const b = await body(), email = str(b.email, 100).toLowerCase(), o = D.otps.get(email);
      if (!o || !o.code || o.until < Date.now()) fail('Kode kedaluwarsa, minta kode baru');
      o.tries++;
      if (o.tries > 5) { o.code = ''; db.put('otps', email, o); fail('Terlalu banyak salah, minta kode baru', 429); }
      db.put('otps', email, o);
      if (sha(str(b.code, 6)) !== o.code) fail('Kode salah');
      db.del('otps', email);
      const u = userByEmail(email);
      if (u) {
        if (u.banned) fail('Akun ini diblokir admin', 403);
        return json(res, { token: newSession(u), user: mine(u) });
      }
      const regToken = rand(24);
      regs.set(regToken, { email, until: Date.now() + 1800000 });
      return json(res, { needProfile: true, regToken });
    }

    const session = token && D.sessions.get(sha(token));
    const me = session && D.users.get(session.user);
    const reg = token && regs.get(token);
    const registering = reg && reg.until > Date.now();

    // ---------- upload foto / voice note ----------
    if (post && p === '/upload') {
      if (!(me && !me.banned) && !registering) fail('Silakan login lagi', 401);
      if (limited('up' + (me ? me.id : token), me ? 30 : 5)) fail('Terlalu sering upload', 429);
      const buf = await readBody(req, 8 * 1024 * 1024), ext = sniff(buf);
      if (!ext) fail('Hanya foto (jpg/png/webp) atau voice note');
      const name = rand(16) + '.' + ext;
      await fs.promises.writeFile(path.join(UP, name), buf);
      return json(res, { url: '/media/' + name });
    }

    // ---------- daftar akun baru ----------
    const profile = (b, old) => {
      const name = str(b.name ?? old.name, 40), username = str(b.username ?? old.username, 20).toLowerCase();
      const gender = str(b.gender ?? old.gender, 10), age = Number(b.age ?? old.age);
      if (name.length < 2) fail('Nama minimal 2 huruf');
      if (!/^[a-z0-9_]{3,20}$/.test(username)) fail('Username 3-20 karakter: huruf, angka, _');
      const owner = userByName(username);
      if ((owner && owner.id !== old.id) || roomByName(username)) fail('Username sudah dipakai');
      if (!['pria', 'wanita', 'rahasia'].includes(gender)) fail('Pilih jenis kelamin');
      if (!Number.isInteger(age) || age < 13 || age > 100) fail('Umur wajib diisi (13-100)');
      return { name, username, gender, age };
    };
    if (post && p === '/auth/register') {
      if (!registering) fail('Sesi daftar habis, minta kode lagi', 401);
      const b = await body();
      if (userByEmail(reg.email)) fail('Email sudah terdaftar');
      const u = { id: rand(), email: reg.email, ...profile(b, {}), photo: media(b.photo), bio: '', hideAge: false, blocked: [], created: Date.now() };
      db.put('users', u.id, u);
      regs.delete(token);
      return json(res, { token: newSession(u), user: mine(u) });
    }

    if (!me) fail('Silakan login lagi', 401);
    if (me.banned) fail('Akun ini diblokir admin', 403);
    me.seen = Date.now();

    if (p === '/events') {
      if (!versions.has(me.id)) versions.set(me.id, Date.now());
      const reply = () => json(res, { v: versions.get(me.id) });
      if (Number(q.get('v')) !== versions.get(me.id)) return reply();
      const set = waiting.get(me.id) || new Set();
      waiting.set(me.id, set);
      let timer;
      const done = () => { clearTimeout(timer); set.delete(done); if (!res.writableEnded) reply(); };
      timer = setTimeout(done, 25000);
      set.add(done);
      res.on('close', () => { clearTimeout(timer); set.delete(done); });
      return;
    }

    // ---------- akun ----------
    if (p === '/me' && !post) return json(res, mine(me));
    if (p === '/me' && post) {
      const b = await body();
      Object.assign(me, profile(b, me));
      if (b.photo !== undefined) me.photo = media(b.photo);
      if (b.bio !== undefined) me.bio = str(b.bio, 150);
      if (b.hideAge !== undefined) me.hideAge = !!b.hideAge;
      db.put('users', me.id, me);
      return json(res, mine(me));
    }
    if (post && p === '/logout') { db.del('sessions', sha(token)); return json(res, {}); }
    if (post && p === '/me/delete') { deleteUser(me); return json(res, {}); }
    if (p === '/users') {
      const s = str(q.get('q'), 20).toLowerCase().replace(/^@/, '');
      const list = s.length < 2 ? [] : [...D.users.values()].filter(u => u.id !== me.id && !u.banned && !blockedEither(me, u)
        && (u.username.includes(s) || u.name.toLowerCase().includes(s))).slice(0, 20);
      return json(res, list.map(card));
    }
    if (post && p === '/block') {
      const b = await body();
      if (!D.users.has(b.id) || b.id === me.id) fail('Pengguna tidak ditemukan', 404);
      me.blocked = me.blocked.filter(i => i !== b.id);
      if (b.on) me.blocked.push(b.id);
      db.put('users', me.id, me);
      return json(res, mine(me));
    }
    if (p === '/blocked') return json(res, me.blocked.map(i => card(D.users.get(i))).filter(u => u.id));
    if (post && p === '/report') {
      if (limited('rep' + me.id, 5, 600000)) fail('Terlalu banyak laporan, tunggu sebentar', 429);
      const b = await body(), type = str(b.type, 10), target = str(b.id, 32), reason = str(b.reason, 300);
      if (!['user', 'post', 'chat'].includes(type) || !reason) fail('Isi alasan laporan');
      const id = rand();
      db.put('reports', id, { id, type, target, reason, by: me.username, at: Date.now() });
      return json(res, {});
    }

    // ---------- follow, story, aktivitas ----------
    const followersOf = id => [...D.users.values()].filter(u => (u.following || []).includes(id));
    const visible = u => u && !u.banned && !blockedEither(me, u);
    if (p === '/resolve') {
      const n = str(q.get('u'), 20).toLowerCase(), u = userByName(n), c = roomByName(n);
      if (u && visible(u)) return json(res, { user: card(u) });
      if (c && (c.public || c.members.includes(me.id))) return json(res, { chat: chatView(c, me) });
      fail('Akun tidak ditemukan', 404);
    }
    if (p === '/stats') {
      const u = D.users.get(q.get('id') || me.id);
      if (!visible(u)) fail('Pengguna tidak ditemukan', 404);
      return json(res, { followers: followersOf(u.id).length, following: (u.following || []).length,
        likes: [...D.posts.values()].reduce((n, x) => n + (x.from === u.id ? x.likes.length : 0), 0),
        followed: (me.following || []).includes(u.id) });
    }
    if (post && p === '/follow') {
      const b = await body(), u = D.users.get(b.id);
      if (!visible(u) || u.id === me.id) fail('Pengguna tidak ditemukan', 404);
      me.following = (me.following || []).filter(i => i !== u.id);
      if (b.on) me.following.push(u.id);
      db.put('users', me.id, me);
      return json(res, {});
    }
    if (p === '/follows') {
      const u = D.users.get(q.get('id') || me.id);
      if (!visible(u)) fail('Pengguna tidak ditemukan', 404);
      const list = q.get('type') === 'followers' ? followersOf(u.id) : (u.following || []).map(i => D.users.get(i));
      return json(res, list.filter(visible).map(card));
    }
    if (p === '/stories' && !post) {
      const ids = [me.id, ...(me.following || [])];
      const list = [...D.stories.values()].filter(s => ids.includes(s.from) && Date.now() - s.at < 86400000 && visible(D.users.get(s.from)));
      return json(res, list.sort((a, b) => a.at - b.at).map(s => ({ id: s.id, photo: s.photo, at: s.at, user: card(D.users.get(s.from)) })));
    }
    if (post && p === '/stories') {
      if (limited('story' + me.id, 10, 600000)) fail('Terlalu sering membuat story', 429);
      const photo = media((await body()).photo);
      if (!photo) fail('Pilih foto dulu');
      const id = rand();
      db.put('stories', id, { id, from: me.id, photo, at: Date.now() });
      ping([me.id, ...followersOf(me.id).map(u => u.id)]);
      return json(res, {});
    }
    if (p === '/activity') {
      const list = [];
      for (const x of D.posts.values()) {
        const o = D.users.get(x.from);
        if (x.from === me.id || !visible(o)) continue;
        for (const c of x.comments) if (c.from === me.id) list.push({ text: c.text, at: c.at, post: postView(x, me) });
      }
      return json(res, list.sort((a, b) => b.at - a.at).slice(0, 100));
    }

    // ---------- chat, grup, saluran ----------
    if (p === '/chats' && !post) {
      const list = [...D.chats.values()].filter(c => c.members.includes(me.id) && (c.type !== 'dm' || c.last) && !((c.hidden || {})[me.id] >= (c.lastAt || c.created)))
        .map(c => chatView(c, me)).sort((a, b) => b.lastAt - a.lastAt);
      return json(res, list);
    }
    const roomName = (v, id) => {
      const n = str(v, 21).toLowerCase().replace(/^@/, '');
      if (!/^[a-z0-9_]{3,20}$/.test(n)) fail('Username 3-20 karakter: huruf, angka, _');
      const taken = roomByName(n);
      if (userByName(n) || (taken && taken.id !== id)) fail('Username sudah dipakai');
      return n;
    };
    if (p === '/chats/search') {
      const s = str(q.get('q'), 30).toLowerCase();
      return json(res, [...D.chats.values()].filter(c => c.type !== 'dm' && c.public
        && (c.name.toLowerCase().includes(s.replace(/^@/, '')) || (c.username || '').includes(s.replace(/^@/, ''))))
        .slice(0, 30).map(c => chatView(c, me)));
    }
    if (p === '/chats' && post) {
      const b = await body();
      if (b.type === 'dm') {
        const o = D.users.get(b.userId);
        if (!o || o.id === me.id) fail('Pengguna tidak ditemukan', 404);
        const id = 'dm' + [me.id, o.id].sort().join('');
        let c = D.chats.get(id);
        if (!c) {
          if (blockedEither(me, o)) fail('Tidak bisa chat pengguna ini', 403);
          c = db.put('chats', id, { id, type: 'dm', members: [me.id, o.id], read: {}, created: Date.now() });
        }
        return json(res, chatView(c, me));
      }
      if (!['group', 'channel'].includes(b.type)) fail('Jenis chat tidak valid');
      if (limited('mk' + me.id, 5, 3600000)) fail('Terlalu banyak membuat grup/saluran', 429);
      const name = str(b.name, 40);
      if (name.length < 3) fail('Nama minimal 3 huruf');
      const id = rand(), username = roomName(b.username, id);
      const c = db.put('chats', id, { id, type: b.type, name, username, about: str(b.about, 200), photo: media(b.photo), public: !!b.public,
        owner: me.id, members: [me.id], read: {}, created: Date.now() });
      ping([me.id]);
      return json(res, chatView(c, me));
    }

    let m = /^\/chats\/(\w+)(?:\/(join|leave|members|messages|read|delete|hide))?$/.exec(p);
    if (m) {
      const [, id, action] = m;
      if (!action && !post) return json(res, chatView(chatFor(id, me, false), me));
      if (!action) {
        const c = chatFor(id, me), b = await body();
        if (c.owner !== me.id) fail('Hanya pemilik', 403);
        if (b.username !== undefined) c.username = roomName(b.username, id);
        if (b.name !== undefined) { if (str(b.name, 40).length < 3) fail('Nama minimal 3 huruf'); c.name = str(b.name, 40); }
        if (b.about !== undefined) c.about = str(b.about, 200);
        if (b.photo !== undefined) c.photo = media(b.photo);
        if (b.public !== undefined) c.public = !!b.public;
        if (b.locked !== undefined) c.locked = !!b.locked;
        db.put('chats', id, c); ping(c.members);
        return json(res, chatView(c, me));
      }
      if (action === 'join' && post) {
        const c = chatFor(id, me, false);
        if (c.type === 'dm') fail('Tidak bisa', 403);
        if (!c.members.includes(me.id)) { c.members.push(me.id); db.put('chats', id, c); ping(c.members); }
        return json(res, chatView(c, me));
      }
      const c = chatFor(id, me, !(action === 'messages' && !post));
      if (action === 'hide' && post) {
        c.hidden = { ...(c.hidden || {}), [me.id]: c.lastAt || c.created }; db.put('chats', id, c); ping([me.id]);
        return json(res, {});
      }
      if (action === 'leave' && post) {
        if (c.type === 'dm' || c.owner === me.id) fail('Pemilik harus memakai hapus', 400);
        c.members = c.members.filter(i => i !== me.id); db.put('chats', id, c); ping([...c.members, me.id]);
        return json(res, {});
      }
      if (action === 'delete' && post) {
        if (c.type !== 'dm' && c.owner !== me.id) fail('Hanya pemilik', 403);
        deleteChat(c); return json(res, {});
      }
      if (action === 'members' && !post) return json(res, c.members.map(i => card(D.users.get(i))));
      if (action === 'members' && post) {
        const b = await body(), name = str(b.username, 21).toLowerCase().replace(/^@/, '');
        if (c.owner !== me.id) fail('Hanya pemilik', 403);
        const u = userByName(name);
        if (!u || blockedEither(me, u)) fail('Username tidak ditemukan', 404);
        const has = c.members.includes(u.id);
        if (b.remove) { if (u.id === me.id) fail('Tidak bisa'); c.members = c.members.filter(i => i !== u.id); }
        else if (!has) c.members.push(u.id);
        db.put('chats', id, c); ping([...c.members, u.id]);
        return json(res, {});
      }
      if (action === 'messages' && !post) {
        const before = Number(q.get('before')) || Infinity;
        const list = [...D.messages.values()].filter(x => x.chat === id && x.at < before).sort((a, b) => b.at - a.at).slice(0, 50);
        return json(res, list.map(msgView));
      }
      if (action === 'messages' && post) {
        if (c.locked && c.owner !== me.id) fail('Hanya pemilik yang bisa kirim', 403);
        if (c.type === 'channel' && c.owner !== me.id) fail('Hanya pemilik saluran yang bisa kirim', 403);
        if (c.type === 'dm') {
          const o = D.users.get(c.members.find(i => i !== me.id));
          if (!o || blockedEither(me, o)) fail('Tidak bisa mengirim pesan ke pengguna ini', 403);
        }
        if (limited('msg' + me.id, 60)) fail('Terlalu cepat', 429);
        const b = await body(), type = ['text', 'image', 'voice'].includes(b.type) ? b.type : 'text';
        const text = str(b.text, 2000), file = media(b.media);
        if (type === 'text' ? !text : !file) fail('Pesan kosong');
        const last = c.lastAt || 0;
        const msg = { id: rand(), chat: id, from: me.id, type, text, media: file, dur: Math.max(0, Math.min(600, Number(b.dur) || 0)), at: Math.max(Date.now(), last + 1) };
        db.put('messages', msg.id, msg);
        c.last = msg.id; c.lastAt = msg.at; c.read[me.id] = msg.at;
        db.put('chats', id, c); ping(c.members);
        return json(res, msgView(msg));
      }
      if (action === 'read' && post) {
        if ((c.read[me.id] || 0) < (c.lastAt || 0)) { c.read[me.id] = c.lastAt; db.put('chats', id, c); ping(c.members); }
        return json(res, {});
      }
    }

    m = /^\/messages\/(\w+)\/delete$/.exec(p);
    if (m && post) {
      const msg = D.messages.get(m[1]);
      if (!msg) fail('Pesan tidak ada', 404);
      const c = chatFor(msg.chat, me);
      if (msg.from !== me.id && c.owner !== me.id) fail('Tidak boleh', 403);
      removeMessage(msg); ping(c.members);
      return json(res, {});
    }

    // ---------- postingan jual beli ----------
    if (p === '/posts' && !post) {
      const cat = str(q.get('cat'), 20).toLowerCase(), s = str(q.get('q'), 40).toLowerCase(), by = q.get('user'), saved = q.get('saved'), liked = q.get('liked');
      const before = Number(q.get('before')) || Infinity;
      const list = [...D.posts.values()].filter(x => {
        const u = D.users.get(x.from);
        return u && x.at < before && !blockedEither(me, u) && (!cat || x.category === cat) && (!by || x.from === by)
          && (!saved || (me.saved || []).includes(x.id)) && (!liked || (x.from !== me.id && x.likes.includes(me.id)))
          && (!s || x.text.toLowerCase().includes(s) || x.category.includes(s));
      }).sort((a, b) => b.at - a.at).slice(0, 20);
      return json(res, list.map(x => postView(x, me)));
    }
    if (p === '/categories') {
      const n = {};
      for (const x of D.posts.values()) if (x.category) n[x.category] = (n[x.category] || 0) + 1;
      return json(res, Object.entries(n).sort((a, b) => b[1] - a[1]).slice(0, 15).map(([name, count]) => ({ name, count })));
    }
    if (p === '/posts' && post) {
      if (limited('post' + me.id, 10, 600000)) fail('Terlalu sering posting', 429);
      const b = await body(), text = str(b.text, 2000), photo = media(b.photo);
      if (!text && !photo) fail('Isi tulisan atau foto');
      const category = str(b.category, 30).toLowerCase().replace(/[^a-z0-9_]/g, '').slice(0, 20);
      const price = Math.max(0, Math.min(1e12, Math.floor(Number(b.price) || 0)));
      const x = { id: rand(), from: me.id, text, photo, category, price, sold: false, likes: [], comments: [], at: Date.now() };
      db.put('posts', x.id, x);
      return json(res, postView(x, me));
    }
    m = /^\/posts\/(\w+)\/(like|save|comments|sold|delete)$/.exec(p);
    if (m) {
      const x = D.posts.get(m[1]), action = m[2];
      if (!x) fail('Postingan tidak ada', 404);
      const owner = D.users.get(x.from);
      if (!owner || blockedEither(me, owner)) fail('Postingan tidak tersedia', 404);
      const view = c => ({ id: c.id, text: c.text, at: c.at, user: card(D.users.get(c.from)) });
      if (action === 'comments' && !post) return json(res, x.comments.map(view));
      if (!post) fail('Tidak ditemukan', 404);
      if (action === 'save') {
        me.saved = (me.saved || []).includes(x.id) ? me.saved.filter(i => i !== x.id) : [...(me.saved || []), x.id];
        db.put('users', me.id, me);
      }
      if (action === 'like') x.likes = x.likes.includes(me.id) ? x.likes.filter(i => i !== me.id) : [...x.likes, me.id];
      if (action === 'comments') {
        if (limited('com' + me.id, 20)) fail('Terlalu cepat', 429);
        const text = str((await body()).text, 500);
        if (!text) fail('Komentar kosong');
        x.comments = [...x.comments, { id: rand(), from: me.id, text, at: Date.now() }].slice(-300);
      }
      if (action === 'sold' || action === 'delete') {
        if (x.from !== me.id) fail('Bukan postingan kamu', 403);
        if (action === 'delete') { db.del('posts', x.id); return json(res, {}); }
        x.sold = !x.sold;
      }
      db.put('posts', x.id, x);
      return json(res, postView(x, me));
    }
    fail('Tidak ditemukan', 404);
  }

  return { handle, deleteUser, UP };
};
