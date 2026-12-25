const http = require('http');
const { json } = require('./util');
const PORT = process.env.SERVER_PORT || 20842;

require('./db')().then(db => {
  const api = require('./api')(db);
  const web = require('./web')(db, api);
  http.createServer(async (req, res) => {
    try {
      const u = req.url.split('?')[0];
      if (u.startsWith('/api/')) await api.handle(req, res);
      else await web(req, res, u);
    } catch (e) {
      if (!e.code || typeof e.code !== 'number') console.error(e);
      if (!res.headersSent && !res.destroyed) json(res, { error: typeof e.code === 'number' ? e.message : 'Terjadi kesalahan' }, typeof e.code === 'number' ? e.code : 500);
    }
  }).listen(PORT, '0.0.0.0', () => console.log('Digora jalan di port ' + PORT));
}).catch(e => { console.error('Server gagal jalan:', e.message); process.exit(1); });
