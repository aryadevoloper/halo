# Eternal Clash

*One Arena, Endless Battles.*

Alur aplikasi: video logo → loading (hold bar) → Masuk / Daftar (email) → lobi bergaya MOBA.

- Daftar: email + kata sandi + nama, gender, bendera → kode OTP 6 digit ke email → akun jadi.
- Masuk: email + kata sandi. Jika Verifikasi 2 Langkah aktif → OTP ke email.
- Lupa kata sandi: kode OTP ke email → kata sandi baru.
- Verifikasi 2 langkah diaktifkan dari Lobi → Pengaturan.
- Lobi: profil, BP & diamond, Battle (belum ada gameplay), Toko/Hero/Inventori (isi contoh), dll.

```
lib/        aplikasi Flutter (landscape)
assets/     video intro, background loading, logo
server/     API (Node.js 18+, tanpa dependency)
.github/    workflow build APK
```

## 1. Jalankan API
```
cd server
node server.js          # http://localhost:8080
```
Endpoint: `POST /api/auth/register/start|verify`, `POST /api/auth/login`,
`POST /api/auth/login/verify`, `POST /api/auth/forgot`, `POST /api/auth/reset`,
`GET /api/me`, `POST /api/me/2fa`, `GET /health`.

### Pengiriman email OTP (wajib agar OTP sampai ke inbox)
Tanpa pengaturan ini, kode hanya dicetak di log server (mode dev). Pakai salah satu:
- **Brevo** (gratis 300 email/hari): env `BREVO_API_KEY` dan `MAIL_FROM="Eternal Clash <emailkamu@gmail.com>"`
  (alamat pengirim harus diverifikasi di dashboard Brevo → Senders).
- **Resend**: env `RESEND_API_KEY` dan `MAIL_FROM` (butuh domain sendiri untuk kirim ke orang lain).

Deploy (butuh HTTPS untuk APK release): pakai `server/Dockerfile` di Render / Railway / Fly.io.
Set env `JWT_SECRET` (acak, panjang) dan pasang disk di `/data` supaya data tidak hilang.

## 2. Build APK lewat GitHub
1. Upload semua isi folder ini ke repo GitHub (branch `main`).
2. Repo → Settings → Secrets and variables → Actions → tab **Variables** → New variable:
   `API_URL` = alamat API HTTPS kamu, contoh `https://eternal-clash-api.onrender.com`
3. Tab **Actions** → Build APK → Run workflow (atau push ke `main`).
4. Selesai, unduh `eternal-clash-apk` di bagian Artifacts. Buat tag `v0.1.0` untuk dapat file APK di Releases.

## 3. Build lokal (opsional)
```
flutter create --platforms=android --org com.eternalclash --project-name eternal_clash .
flutter run --dart-define=API_URL=http://10.0.2.2:8080
```
(`10.0.2.2` = localhost dari emulator Android. Di HP asli pakai alamat IP/HTTPS server.)
