// Penyimpanan: MongoDB kalau mongo.txt / MONGO_URL diisi, kalau tidak pakai file data.json.
const fs = require('fs'), path = require('path');
const P = f => path.join(__dirname, f), FILE = P('data.json');
const NAMES = ['users', 'sessions', 'chats', 'messages', 'posts', 'reports', 'otps', 'stories'];

module.exports = async function open() {
  const url = (process.env.MONGO_URL || (fs.existsSync(P('mongo.txt')) ? fs.readFileSync(P('mongo.txt'), 'utf8') : '')).trim();
  const data = {};
  for (const n of NAMES) data[n] = new Map();
  const dirty = new Map(); // "koleksi/id" -> [koleksi, id]
  let cols = null, busy = false;

  if (url) {
    const { MongoClient } = require('mongodb');
    const client = new MongoClient(url);
    await client.connect();
    cols = n => client.db().collection('dg_' + n);
    for (const n of NAMES) for (const { _id, ...v } of await cols(n).find().toArray()) data[n].set(_id, v);
    console.log('Database: MongoDB');
  } else {
    if (fs.existsSync(FILE)) {
      const j = JSON.parse(fs.readFileSync(FILE));
      for (const n of NAMES) for (const [k, v] of j[n] || []) data[n].set(k, v);
    }
    console.log('Database: data.json (isi mongo.txt kalau mau pakai MongoDB)');
  }

  async function flush() {
    if (busy || !dirty.size) return;
    busy = true;
    const batch = [...dirty];
    dirty.clear();
    try {
      if (cols) {
        for (const [, [n, id]] of batch) {
          const v = data[n].get(id);
          if (v) await cols(n).replaceOne({ _id: id }, v, { upsert: true });
          else await cols(n).deleteOne({ _id: id });
        }
      } else {
        const j = {};
        for (const n of NAMES) j[n] = [...data[n]];
        fs.writeFileSync(FILE + '.tmp', JSON.stringify(j));
        fs.renameSync(FILE + '.tmp', FILE);
      }
    } catch (e) {
      console.error('Gagal menyimpan:', e.message);
      for (const [k, v] of batch) dirty.set(k, v);
    }
    busy = false;
  }
  setInterval(flush, 700).unref();
  for (const s of ['SIGINT', 'SIGTERM']) process.on(s, async () => { await flush(); process.exit(0); });

  return {
    data,
    put(n, id, v) { data[n].set(id, v); dirty.set(n + '/' + id, [n, id]); return v; },
    del(n, id) { data[n].delete(id); dirty.set(n + '/' + id, [n, id]); }
  };
};
