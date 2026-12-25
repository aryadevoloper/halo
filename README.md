# Digora (Flutter)

## Build lewat GitHub (bisa dari HP)
1. Buat repo **private**, upload `digora-app.zip` (jangan diekstrak).
2. Add file > Create new file, nama `.github/workflows/build-apk.yml`, tempel isi `build-apk.yml` (ada di dalam zip ini, buka lewat file manager HP).
3. Build jalan otomatis (tab Actions). Setiap `digora-app.zip` diganti, build ulang sendiri.
4. Selesai: unduh artifact `Digora-APK`.

Tes tanpa domain HTTPS: isi alamat server `http://IP-SERVER:20842`.

`digora-debug.keystore` adalah kunci tanda tangan APK. Simpan baik-baik dan jangan disebar.
