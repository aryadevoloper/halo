const crypto = require('crypto');
const rand = (n = 8) => crypto.randomBytes(n).toString('hex');
const sha = s => crypto.createHash('sha256').update(s).digest('hex');
const hits = new Map();
setInterval(() => { const now = Date.now(); for (const [k, v] of hits) if (v.until < now) hits.delete(k); }, 60000).unref();
// true kalau sudah lewat batas
function limited(key, max, ms = 60000) {
  let h = hits.get(key);
  if (!h || h.until < Date.now()) hits.set(key, h = { n: 0, until: Date.now() + ms });
  return ++h.n > max;
}
const ip = req => req.headers['cf-connecting-ip'] || req.socket.remoteAddress;
const json = (res, o, code = 200) => { res.writeHead(code, { 'Content-Type': 'application/json' }); res.end(JSON.stringify(o)); };
function readBody(req, max) {
  return new Promise((ok, no) => {
    const parts = []; let n = 0;
    req.on('data', d => {
      n += d.length;
      if (n > max) { no(Object.assign(new Error('Ukuran terlalu besar'), { code: 413 })); req.destroy(); }
      else parts.push(d);
    });
    req.on('end', () => ok(Buffer.concat(parts)));
    req.on('error', no);
  });
}
module.exports = { rand, sha, limited, ip, json, readBody };
