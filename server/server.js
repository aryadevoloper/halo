'use strict';
// Eternal Clash API - tanpa dependency, cukup Node 18+.
const http = require('http');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const PORT = process.env.PORT || 8080;
const DATA_DIR = process.env.DATA_DIR || path.join(__dirname, 'data');
const DB_FILE = path.join(DATA_DIR, 'db.json');
fs.mkdirSync(DATA_DIR, { recursive: true });

let db = { secret: null, players: {}, emails: {} };
try { db = Object.assign(db, JSON.parse(fs.readFileSync(DB_FILE, 'utf8'))); } catch (_) {}
const SECRET = process.env.JWT_SECRET || db.secret || (db.secret = crypto.randomBytes(32).toString('hex'));

function save() {
  const tmp = DB_FILE + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(db));
  fs.renameSync(tmp, DB_FILE);
}
save();

// ---------- token (HS256 JWT) ----------
const b64 = (s) => Buffer.from(s).toString('base64url');
const hmac = (s) => crypto.createHmac('sha256', SECRET).update(s).digest();
function sign(payload) {
  const h = b64(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const p = b64(JSON.stringify(payload));
  return `${h}.${p}.${hmac(h + '.' + p).toString('base64url')}`;
}
function verify(token) {
  const parts = String(token || '').split('.');
  if (parts.length !== 3) return null;
  const exp = hmac(parts[0] + '.' + parts[1]);
  const got = Buffer.from(parts[2], 'base64url');
  if (got.length !== exp.length || !crypto.timingSafeEqual(got, exp)) return null;
  try {
    const p = JSON.parse(Buffer.from(parts[1], 'base64url').toString());
    return p.exp > Date.now() / 1000 ? p : null;
  } catch (_) { return null; }
}
const issue = (id) => sign({ sub: id, exp: Math.floor(Date.now() / 1000) + 60 * 60 * 24 * 30 });

// ---------- password ----------
function hashPw(pw) {
  const salt = crypto.randomBytes(16);
  return salt.toString('hex') + ':' + crypto.scryptSync(pw, salt, 64).toString('hex');
}
function checkPw(pw, stored) {
  const [s, h] = String(stored || '').split(':');
  if (!s || !h) return false;
  const a = crypto.scryptSync(pw, Buffer.from(s, 'hex'), 64);
  const b = Buffer.from(h, 'hex');
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}

// ---------- helpers ----------
class HttpError extends Error {
  constructor(status, message, code) { super(message); this.status = status; this.code = code; }
}
const pub = (p) => ({
  id: p.id, name: p.name, gender: p.gender, country: p.country, email: p.email || null,
  twofa: !!p.twofa, level: p.level || 1, gold: p.gold || 0, diamonds: p.diamonds || 0, createdAt: p.createdAt,
});

const hits = new Map();
function limit(ip, max = 40) {
  const now = Date.now();
  const r = hits.get(ip);
  if (!r || now - r.t > 60000) { hits.set(ip, { n: 1, t: now }); return; }
  if (++r.n > max) throw new HttpError(429, 'Terlalu banyak percobaan. Coba lagi sebentar.', 'rate_limited');
}
setInterval(() => {
  const now = Date.now();
  for (const [k, v] of hits) if (now - v.t > 60000) hits.delete(k);
  for (const [k, v] of otps) if (v.exp < now) otps.delete(k);
}, 60000).unref();

function readBody(req) {
  return new Promise((resolve, reject) => {
    let size = 0; const chunks = [];
    req.on('data', (c) => {
      size += c.length;
      if (size > 10 * 1024) { reject(new HttpError(413, 'Data terlalu besar.', 'too_large')); req.destroy(); return; }
      chunks.push(c);
    });
    req.on('end', () => {
      if (!chunks.length) return resolve({});
      try { resolve(JSON.parse(Buffer.concat(chunks).toString())); }
      catch (_) { reject(new HttpError(400, 'Format data salah.', 'bad_json')); }
    });
    req.on('error', reject);
  });
}
function authed(req) {
  const m = /^Bearer (.+)$/.exec(req.headers.authorization || '');
  const p = m && verify(m[1]);
  const player = p && db.players[p.sub];
  if (!player) throw new HttpError(401, 'Sesi berakhir. Silakan masuk lagi.', 'unauthorized');
  return player;
}

// ---------- validasi ----------
function vEmail(e) {
  e = String(e || '').trim().toLowerCase();
  if (e.length > 120 || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(e)) throw new HttpError(400, 'Email tidak valid.', 'bad_email');
  return e;
}
function vPass(p) {
  p = String(p || '');
  if (p.length < 8 || p.length > 64) throw new HttpError(400, 'Kata sandi 8-64 karakter.', 'bad_password');
  return p;
}
function vName(n) {
  n = String(n || '').trim().replace(/\s+/g, ' ');
  if (!/^[\p{L}\p{N}_ ]{3,16}$/u.test(n)) throw new HttpError(400, 'Nama 3-16 karakter (huruf, angka, spasi, _).', 'bad_name');
  return n;
}
function vProfile(b) {
  const name = vName(b.name);
  if (!['male', 'female'].includes(b.gender)) throw new HttpError(400, 'Pilih gender.', 'bad_gender');
  const country = String(b.country || '').toUpperCase();
  if (!/^[A-Z]{2}$/.test(country)) throw new HttpError(400, 'Pilih bendera negara.', 'bad_country');
  return { name, gender: b.gender, country };
}

// ---------- email ----------
async function sendMail(to, subject, html) {
  const from = process.env.MAIL_FROM || '';
  if (process.env.BREVO_API_KEY) {
    const m = /^(.*)<(.+)>$/.exec(from);
    const sender = m ? { name: m[1].trim() || 'Eternal Clash', email: m[2].trim() } : { name: 'Eternal Clash', email: from };
    const r = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: { 'api-key': process.env.BREVO_API_KEY, 'content-type': 'application/json', accept: 'application/json' },
      body: JSON.stringify({ sender, to: [{ email: to }], subject, htmlContent: html }),
    });
    if (!r.ok) throw new Error('brevo ' + r.status + ' ' + (await r.text()));
    return;
  }
  if (process.env.RESEND_API_KEY) {
    const r = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: { Authorization: 'Bearer ' + process.env.RESEND_API_KEY, 'content-type': 'application/json' },
      body: JSON.stringify({ from, to: [to], subject, html }),
    });
    if (!r.ok) throw new Error('resend ' + r.status + ' ' + (await r.text()));
    return;
  }
  // Mode pengembangan: kode dicetak di log server.
  console.log(`[DEV EMAIL] ke=${to} | ${subject} | ${html.replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim()}`);
}

// ---------- OTP ----------
const otps = new Map();
const sha = (s) => crypto.createHash('sha256').update(String(s)).digest();
const SUBJECT = { register: 'Verifikasi pendaftaran', login: 'Kode masuk', reset: 'Atur ulang kata sandi' };

async function sendOtp(purpose, email, data) {
  const key = purpose + ':' + email;
  const old = otps.get(key);
  if (old && Date.now() - old.sentAt < 45000) throw new HttpError(429, 'Tunggu 45 detik sebelum meminta kode baru.', 'cooldown');
  const code = String(crypto.randomInt(0, 1000000)).padStart(6, '0');
  otps.set(key, { hash: sha(code), exp: Date.now() + 10 * 60000, tries: 0, sentAt: Date.now(), data });
  const html = `<div style="font-family:Arial,sans-serif"><h2>Eternal Clash</h2><p>${SUBJECT[purpose]}. Kode kamu:</p>` +
    `<p style="font-size:30px;letter-spacing:6px;font-weight:bold">${code}</p><p>Berlaku 10 menit. Jangan bagikan kode ini ke siapa pun.</p></div>`;
  try { await sendMail(email, `Eternal Clash - ${SUBJECT[purpose]}: ${code}`, html); }
  catch (e) { otps.delete(key); console.error(e.message); throw new HttpError(502, 'Gagal mengirim email. Coba lagi nanti.', 'mail_failed'); }
}
function checkOtp(purpose, email, code) {
  const key = purpose + ':' + email;
  const r = otps.get(key);
  if (!r || r.exp < Date.now()) throw new HttpError(400, 'Kode kedaluwarsa. Minta kode baru.', 'otp_expired');
  if (++r.tries > 5) { otps.delete(key); throw new HttpError(429, 'Terlalu banyak salah. Minta kode baru.', 'otp_locked'); }
  const a = sha(String(code || '').trim());
  if (!crypto.timingSafeEqual(a, r.hash)) throw new HttpError(400, 'Kode salah.', 'otp_wrong');
  otps.delete(key);
  return r.data;
}

function createPlayer(email, pwHash, profile) {
  const id = 'p_' + crypto.randomBytes(8).toString('hex');
  const p = { id, email, pw: pwHash, twofa: false, ...profile, level: 1, gold: 5000, diamonds: 50, createdAt: Date.now() };
  db.players[id] = p; db.emails[email] = id; save();
  return p;
}
const byEmail = (email) => db.players[db.emails[email]];

// ---------- routes ----------
const routes = {
  'GET /health': async () => ({ ok: true }),

  // Daftar langkah 1: kirim OTP ke email
  'POST /api/auth/register/start': async (req, b) => {
    const email = vEmail(b.email), password = vPass(b.password), profile = vProfile(b);
    if (byEmail(email)) throw new HttpError(409, 'Email sudah terdaftar. Silakan masuk.', 'email_taken');
    await sendOtp('register', email, { pw: hashPw(password), profile });
    return { ok: true };
  },
  // Daftar langkah 2: cek OTP, buat akun
  'POST /api/auth/register/verify': async (req, b) => {
    const email = vEmail(b.email);
    if (byEmail(email)) throw new HttpError(409, 'Email sudah terdaftar. Silakan masuk.', 'email_taken');
    const d = checkOtp('register', email, b.code);
    const p = createPlayer(email, d.pw, d.profile);
    return { token: issue(p.id), player: pub(p) };
  },

  'POST /api/auth/login': async (req, b) => {
    const email = vEmail(b.email);
    const p = byEmail(email);
    if (!p || !checkPw(String(b.password || ''), p.pw)) throw new HttpError(401, 'Email atau kata sandi salah.', 'bad_login');
    if (p.twofa) { await sendOtp('login', email, { id: p.id }); return { needOtp: true }; }
    return { token: issue(p.id), player: pub(p) };
  },
  'POST /api/auth/login/verify': async (req, b) => {
    const email = vEmail(b.email);
    const d = checkOtp('login', email, b.code);
    const p = db.players[d.id];
    if (!p) throw new HttpError(401, 'Akun tidak ditemukan.', 'bad_login');
    return { token: issue(p.id), player: pub(p) };
  },

  'POST /api/auth/forgot': async (req, b) => {
    const email = vEmail(b.email);
    const p = byEmail(email);
    if (p) await sendOtp('reset', email, { id: p.id });
    return { ok: true }; // selalu ok, supaya email tidak bisa ditebak
  },
  'POST /api/auth/reset': async (req, b) => {
    const email = vEmail(b.email), password = vPass(b.password);
    const d = checkOtp('reset', email, b.code);
    const p = db.players[d.id];
    if (!p) throw new HttpError(400, 'Akun tidak ditemukan.', 'no_account');
    p.pw = hashPw(password); save();
    return { ok: true };
  },

  'GET /api/me': async (req) => ({ player: pub(authed(req)) }),
  'POST /api/me/2fa': async (req, b) => {
    const p = authed(req);
    if (!p.email) throw new HttpError(400, 'Akun ini belum punya email.', 'no_email');
    p.twofa = !!b.enabled; save();
    return { player: pub(p) };
  },
};

const server = http.createServer(async (req, res) => {
  const send = (status, obj) => {
    res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
    res.end(JSON.stringify(obj));
  };
  try {
    const url = new URL(req.url, 'http://x');
    const handler = routes[`${req.method} ${url.pathname}`];
    if (!handler) throw new HttpError(404, 'Tidak ditemukan.', 'not_found');
    if (url.pathname.startsWith('/api/auth/')) limit(req.headers['x-forwarded-for'] || req.socket.remoteAddress);
    const body = req.method === 'POST' ? await readBody(req) : {};
    send(200, await handler(req, body));
  } catch (e) {
    if (e instanceof HttpError) return send(e.status, { error: e.message, code: e.code });
    console.error(e);
    send(500, { error: 'Kesalahan server.', code: 'server_error' });
  }
});
server.listen(PORT, () => console.log(`Eternal Clash API di port ${PORT}`));
