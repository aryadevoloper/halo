# Digora Server + Web (digoramarket.my.id)

## 1. Jalankan di panel
1. Upload semua isi zip ke server Node.js (Node 18 ke atas).
2. Jalankan `npm install` lalu `npm start` (panel biasanya otomatis).
3. Catat **PASSWORD ADMIN** yang muncul di console (cuma sekali).
   Lupa? Set variabel `ADMIN_PASSWORD` lalu restart.

Port: `SERVER_PORT` dari panel, bawaan 20842. Kalau AryaGame masih jalan di port itu,
Digora harus di server/port lain.

## 2. Email OTP (wajib sebelum dipakai orang)
Salin `mail.json.contoh` jadi `mail.json`, isi email Gmail + **App Password**
(Akun Google > Keamanan > Verifikasi 2 Langkah > Sandi aplikasi).
Tanpa mail.json, kode OTP hanya muncul di console (mode tes).

## 3. Database
Isi `mongo.txt` dengan connection string MongoDB. Kalau kosong, data disimpan di `data.json`.
Foto dan voice note ada di folder `uploads/` (ikut di-backup).

## 4. Domain
Cloudflare: record A `digoramarket.my.id` ke IP server (proxy oranye ON),
SSL/TLS mode Flexible, lalu Rules > Origin Rules > Destination Port = 20842.
Tes: buka https://digoramarket.my.id

## 5. Upload APK
Buka https://digoramarket.my.id/admin, login, pilih APK, Upload.
