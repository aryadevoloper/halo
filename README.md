# XBoost

Game booster Flutter (landscape), tema merah. **Tanpa root dan tanpa Shizuku.**
Menampilkan overlay CPU, RAM, suhu, baterai, dan FPS di atas game.

Dibuat oleh **Adfaya Fathin Arya** - https://adfayafathinarya.my.id

Package / applicationId: `com.adfayafathinarya.xboost`

## Fitur
- Layar loading: video logo X dengan suara (tanpa teks kredit)
- Layar utama ala X-Boost bertema merah: HUD (CPU, RAM, suhu, baterai, jaringan, ROM, Hz layar),
  carousel game, waktu main, tombol **Mulai**, logo XBoost di bawah
- Tombol **i** di pojok kanan bawah = kredit pembuat
- Tombol **Mulai**: tutup aplikasi latar belakang, Jangan Ganggu, layar tetap menyala,
  overlay (CPU, RAM, suhu, baterai, FPS), lalu buka game

## Cara FPS dan CPU terbaca tanpa Shizuku
- **FPS**: dihitung dari jumlah pembaruan layar per detik lewat rekam layar resmi Android
  (MediaProjection) beresolusi sangat kecil. Gambar tidak disimpan/dikirim, langsung dibuang
  setelah dihitung. Android menampilkan jendela izin tiap kali Mulai ditekan. Kalau ditolak,
  overlay tetap jalan tapi FPS tampil `--`.
- **CPU**: baca `/proc/stat` kalau HP mengizinkan; kalau tidak, perkiraan dari clock tiap core
  (`/sys/devices/system/cpu/cpuN/cpufreq`). Ini perkiraan, dan di sebagian HP tetap `--`.

## Aset
- `assets/images/xlogo.png` logo X (dalam aplikasi), `logo.png` / `logo_fg.png` ikon aplikasi
- `assets/images/xboost_wordmark.png` tulisan XBoost (bagian bawah)
- `assets/video/loading.mp4` video loading + audio

## Build tanpa komputer (GitHub Actions)
1. Buat repo GitHub, upload semua isi folder ini (termasuk `.github/workflows/build.yml`).
2. Tab Actions, jalankan "Build XBoost APK" (atau otomatis saat push).
3. Unduh artifact `XBoost-apk`, pasang `app-release.apk`.
Kerangka Android dan ikon dibuat otomatis oleh workflow. minSdk 26.

## Musik (v3)

Menu musik (tombol ♪ di layar utama), tampilan potret: cari, Home, Playlist, Unduh, Pengaturan.

- Pencarian lagu/artis/album/playlist: `dart_ytmusic_api` (tanpa API key).
- Stream & unduhan audio: `youtube_explode_dart`. Pemutar: `just_audio` + `just_audio_background`.
- Lirik: LRCLIB (`/api/get`, cadangan `/api/search`), disimpan lokal supaya bisa offline.
- Pengaturan: **Jendela Mengambang** (logo ♪ saat keluar aplikasi) dan **Lirik Berjalan** (teks saja, tidak bisa disentuh).
  Keduanya butuh izin "Tampil di atas aplikasi lain".
