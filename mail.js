// Kirim kode OTP lewat SMTP (mail.json). Tanpa mail.json, kode muncul di console server (untuk tes).
const fs = require('fs'), path = require('path');
const F = path.join(__dirname, 'mail.json');
let transport = null, cfg = null;
module.exports = async function sendOtp(email, code) {
  if (!fs.existsSync(F)) return console.log(`[MODE TES] OTP untuk ${email}: ${code}`);
  if (!transport) {
    cfg = JSON.parse(fs.readFileSync(F));
    transport = require('nodemailer').createTransport({ host: cfg.host, port: cfg.port, secure: cfg.secure, auth: { user: cfg.user, pass: cfg.pass } });
  }
  await transport.sendMail({
    from: cfg.from || cfg.user, to: email, subject: `${code} adalah kode masuk Digora`,
    text: `Kode masuk Digora kamu: ${code}\nBerlaku 10 menit. Jangan berikan kode ini ke siapa pun, termasuk yang mengaku admin.`
  });
};
