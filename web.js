// Halaman web: unduh APK, dan panel admin (upload APK, laporan, blokir akun).
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const { rand, limited, ip, json, readBody } = require('./util');
const P = f => path.join(__dirname, f), FILE = P('web.json'), APK = P('digora.apk');

module.exports = (db, api) => {
  const info = fs.existsSync(FILE) ? JSON.parse(fs.readFileSync(FILE))
    : { version: '1.0.0', notes: 'Rilis pertama', updated: 0, total: 0, admin: null };
  const save = () => { fs.writeFileSync(FILE + '.tmp', JSON.stringify(info)); fs.renameSync(FILE + '.tmp', FILE); };
  const hash = (p, s) => crypto.scryptSync(p, s, 32).toString('hex');
  if (!info.admin || process.env.ADMIN_PASSWORD) {
    const pw = process.env.ADMIN_PASSWORD || rand(6), salt = rand(16);
    info.admin = { salt, hash: hash(pw, salt) }; save();
    if (!process.env.ADMIN_PASSWORD) console.log('PASSWORD ADMIN (catat, cuma muncul sekali): ' + pw);
  }
  let session = '', until = 0;
  const send = (res, file, type, extra = {}) => fs.stat(file, (e, s) => {
    if (e || !s.isFile()) { res.writeHead(404); return res.end('File tidak ada'); }
    res.writeHead(200, { 'Content-Type': type, 'Content-Length': s.size, 'X-Content-Type-Options': 'nosniff', ...extra });
    fs.createReadStream(file).pipe(res);
  });
  const TYPES = { jpg: 'image/jpeg', png: 'image/png', webp: 'image/webp', m4a: 'audio/mp4' };

  // voice note butuh dukungan Range supaya bisa diputar di Android
  function sendMedia(req, res, name) {
    const file = path.join(api.UP, name), type = TYPES[name.split('.')[1]];
    fs.stat(file, (e, s) => {
      if (e) { res.writeHead(404); return res.end(); }
      const head = { 'Content-Type': type, 'Accept-Ranges': 'bytes', 'Cache-Control': 'public, max-age=31536000', 'X-Content-Type-Options': 'nosniff' };
      const r = /^bytes=(\d*)-(\d*)$/.exec(req.headers.range || '');
      if (!r || (!r[1] && !r[2])) { res.writeHead(200, { ...head, 'Content-Length': s.size }); return fs.createReadStream(file).pipe(res); }
      const start = r[1] ? Number(r[1]) : Math.max(0, s.size - Number(r[2]));
      const end = r[1] && r[2] ? Math.min(Number(r[2]), s.size - 1) : s.size - 1;
      if (start > end) { res.writeHead(416, { 'Content-Range': `bytes */${s.size}` }); return res.end(); }
      res.writeHead(206, { ...head, 'Content-Range': `bytes ${start}-${end}/${s.size}`, 'Content-Length': end - start + 1 });
      fs.createReadStream(file, { start, end }).pipe(res);
    });
  }

  const esc = s => String(s || '').replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
  function profilePage(res, x) {
    const photo = x.photo ? `<img src="${esc(x.photo)}" alt="">` : '';
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8', 'X-Content-Type-Options': 'nosniff' });
    res.end(`<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${esc(x.name)} di Digora Market</title>
<style>body{font-family:sans-serif;text-align:center;margin:40px 24px;color-scheme:light dark}img{width:112px;height:112px;border-radius:50%;object-fit:cover}a{display:block;max-width:320px;margin:12px auto;padding:14px;border-radius:14px;background:#008a2b;color:#fff;text-decoration:none;font-weight:700}</style>
${photo}<h2>${esc(x.name)}</h2><p>@${esc(x.username)}</p><p>${esc(x.bio || x.about)}</p>
<a href="digora://u/${esc(x.username)}">Buka di aplikasi</a><a href="/download">Unduh Digora Market</a>`);
  }

  return async function handle(req, res, u) {
    if (u === '/' || u === '/admin') return send(res, P(u === '/' ? 'public/index.html' : 'public/admin.html'), 'text/html; charset=utf-8');
    if (u === '/logo.png') return send(res, P('public/logo.png'), 'image/png');
    if (/^\/media\/[a-f0-9]{32}\.(jpg|png|webp|m4a)$/.test(u)) return sendMedia(req, res, u.slice(7));
    if (u === '/download') {
      if (limited('dl' + ip(req), 5)) return json(res, { error: 'Tunggu sebentar' }, 429);
      if (!fs.existsSync(APK)) { res.writeHead(404); return res.end('APK belum diupload'); }
      info.total++; save();
      return send(res, APK, 'application/vnd.android.package-archive', { 'Content-Disposition': 'attachment; filename="Digora.apk"' });
    }
    if (u === '/web/info') return json(res, { version: info.version, notes: info.notes, updated: info.updated, total: info.total,
      size: fs.existsSync(APK) ? fs.statSync(APK).size : 0 });
    const name = /^\/([a-z0-9_]{3,20})$/.exec(u)?.[1];
    if (name && req.method === 'GET') {
      const all = [...db.data.users.values()].filter(x => !x.banned);
      const x = all.find(v => v.username === name) || [...db.data.chats.values()].find(v => v.username === name && v.public);
      if (x) return profilePage(res, x);
    }
    if (req.method !== 'POST') return json(res, { error: 'Tidak ditemukan' }, 404);
    const admin = () => session && Date.now() < until && req.headers.authorization === 'Bearer ' + session;

    if (u === '/web/upload') {
      if (!admin()) return json(res, { error: 'Login dulu' }, 401);
      const tmp = APK + '.tmp', w = fs.createWriteStream(tmp);
      let n = 0;
      req.on('data', d => { n += d.length; if (n > 2e8) req.destroy(); });
      req.on('aborted', () => { w.destroy(); fs.rm(tmp, () => {}); });
      req.pipe(w);
      w.on('finish', () => {
        const h = Buffer.alloc(2), fd = fs.openSync(tmp);
        fs.readSync(fd, h, 0, 2, 0); fs.closeSync(fd);
        if (!req.complete || h.toString() !== 'PK') { fs.rmSync(tmp, { force: true }); return json(res, { error: 'Bukan file APK' }, 400); }
        fs.renameSync(tmp, APK); info.updated = Date.now(); save(); json(res, { ok: true });
      });
      return;
    }
    if (u !== '/web/admin') return json(res, { error: 'Tidak ditemukan' }, 404);
    const m = JSON.parse((await readBody(req, 10000)).toString() || '{}');
    if (m.action === 'login') {
      if (limited('adm' + ip(req), 5) || limited('admall', 30)) return json(res, { error: 'Tunggu 1 menit' }, 429);
      if (hash(String(m.pw), info.admin.salt) !== info.admin.hash) return json(res, { error: 'Password salah' }, 401);
      session = rand(24); until = Date.now() + 3600000;
      return json(res, { token: session });
    }
    if (!admin()) return json(res, { error: 'Login dulu' }, 401);
    const D = db.data;
    if (m.action === 'info') { info.version = String(m.version || info.version).slice(0, 20); info.notes = String(m.notes || '').slice(0, 500); info.updated = Date.now(); save(); }
    if (m.action === 'ban') { const x = D.users.get(m.id); if (x) { x.banned = !x.banned; db.put('users', x.id, x); } }
    if (m.action === 'delpost') db.del('posts', String(m.id));
    if (m.action === 'delreport') db.del('reports', String(m.id));
    const reports = [...D.reports.values()].sort((a, b) => b.at - a.at).slice(0, 100).map(r => {
      const post = r.type === 'post' ? D.posts.get(r.target) : null, chat = r.type === 'chat' ? D.chats.get(r.target) : null;
      const user = D.users.get(r.type === 'user' ? r.target : post ? post.from : chat ? chat.owner : '');
      return { ...r, userId: user?.id || '', username: user?.username || '(terhapus)', banned: !!user?.banned,
        preview: post ? post.text.slice(0, 150) : chat ? chat.name : '' };
    });
    json(res, { version: info.version, notes: info.notes, total: info.total, users: D.users.size, posts: D.posts.size, chats: D.chats.size, reports });
  };
};
