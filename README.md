# AFile AI

File manager Android (ala ZArchiver) dengan asisten AI Gemini 2.5 Flash-Lite untuk audit & merapikan penyimpanan.

## API key (tanpa .env / GitHub Secrets)
Tiap user memasukkan API key Gemini sendiri: buka tab **AI** -> ikon gear (Pengaturan) -> tempel key -> Simpan.
Key disimpan terenkripsi di perangkat (flutter_secure_storage). Dapatkan key gratis di https://aistudio.google.com/apikey

## Build lewat GitHub Actions
1. Buat repo GitHub, push seluruh isi folder ini ke branch `main`.
2. Buka tab **Actions** -> workflow **Build APK** berjalan otomatis (atau Run workflow manual).
3. Setelah selesai, unduh artifact **AFile-AI-apk**. Untuk HP modern pilih `app-arm64-v8a-release.apk`.
Tidak ada secret yang perlu diatur.

## Struktur
lib/core (model, util) - lib/services (scanner, file ops, gemini, history, executor, izin) - lib/ui (halaman)
Scaffold Android (gradle, ikon) di-generate otomatis oleh workflow; hanya AndroidManifest.xml yang dipakai dari repo.
