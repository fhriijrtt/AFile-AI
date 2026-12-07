<div align="center">
  <img src="assets/icon.png" alt="Yara AI" width="110">
  <h1>Yara AI</h1>
  <p><b>File manager Android bergaya ZArchiver, dilengkapi asisten AI Gemini untuk mengaudit dan merapikan penyimpanan HP.</b></p>

  [![Latest Release](https://img.shields.io/github/v/release/fhriijrtt/AFile-AI?label=Latest%20Release&color=6366F1&style=for-the-badge&logo=github)](https://github.com/fhriijrtt/AFile-AI/releases/latest)
  [![Build APK](https://img.shields.io/github/actions/workflow/status/fhriijrtt/AFile-AI/build_apk.yml?branch=main&label=Build%20APK&style=for-the-badge&logo=githubactions&logoColor=white)](https://github.com/fhriijrtt/AFile-AI/actions/workflows/build_apk.yml)
  [![Android](https://img.shields.io/badge/Android-7.0%2B-3DDC84.svg?style=for-the-badge&logo=android&logoColor=white)](#-cara-install-di-android)
  [![Flutter](https://img.shields.io/badge/Flutter-Dart-02569B.svg?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
  [![Gemini](https://img.shields.io/badge/Gemini-2.5%20Flash--Lite-8E75B2.svg?style=for-the-badge&logo=googlegemini&logoColor=white)](https://aistudio.google.com/apikey)

  <br>

  **[📥 Unduh APK Terbaru](https://github.com/fhriijrtt/AFile-AI/releases/latest/download/AFile-AI-arm64.apk)** &bull; **[🌐 Semua Rilis](https://github.com/fhriijrtt/AFile-AI/releases)** &bull; **[🔑 Dapatkan API Key Gemini](https://aistudio.google.com/apikey)** &bull; **[👤 Portofolio fhrii](https://fhaori.vercel.app/)**
</div>

---

## ✨ Fitur Utama

| Fitur | Keterangan |
|---|---|
| 🗂️ **File Explorer** | Jelajahi penyimpanan internal dan SD card. Salin, potong, tempel, ubah nama, dan hapus dalam satu tampilan. |
| 🗜️ **ZIP & Ekstrak** | Kompres file atau folder ke ZIP, dan ekstrak arsip langsung dari explorer. |
| 🤖 **Asisten Yara AI** | Chat dengan Yara untuk memindai penyimpanan, lalu AI menyusun rencana rapi-rapi: kelompokkan file coding, foto, dan video ke folder `Rapi/`. |
| 🔍 **Deteksi Duplikat** | File identik dikenali lewat hash MD5. AI hanya menyisakan satu salinan di tiap grup. |
| ✅ **Konfirmasi Dulu** | Semua aksi AI (pindah, hapus, buat folder) tampil sebagai daftar. Kamu pilih mana yang dijalankan. |
| ♻️ **Sampah & Riwayat** | Hapus berarti dipindah ke Sampah internal, jadi masih bisa dikembalikan lewat tab **Riwayat**. |
| 🔐 **API Key Pribadi** | Key Gemini milik kamu sendiri, disimpan terenkripsi di perangkat. Tidak ada secret di repo atau build. |

> [!IMPORTANT]
> AI **hanya menerima metadata** (path, ukuran, tanggal), bukan isi file. Dokumen, foto, dan kode yang unik tidak akan dihapus. AI hanya boleh menghapus duplikat MD5 identik dan sampah yang jelas (`.tmp`, `.log`, `.cache`, file 0 byte).

---

## 📲 Unduh

Tautan di bawah **selalu mengarah ke rilis terbaru** tanpa perlu login GitHub:

| Berkas Unduhan | Arsitektur | Rekomendasi |
|---|---|---|
| **[AFile-AI-arm64.apk](https://github.com/fhriijrtt/AFile-AI/releases/latest/download/AFile-AI-arm64.apk)** | ARM 64-bit (`arm64-v8a`) | ⭐ **Direkomendasikan** untuk hampir semua HP Android modern. |
| **[AFile-AI-arm32.apk](https://github.com/fhriijrtt/AFile-AI/releases/latest/download/AFile-AI-arm32.apk)** | ARM 32-bit (`armeabi-v7a`) | Untuk HP Android lama. |
| **[AFile-AI-universal.apk](https://github.com/fhriijrtt/AFile-AI/releases/latest/download/AFile-AI-universal.apk)** | Semua arsitektur | Kalau ragu memilih versi. Ukurannya lebih besar. |
| **[SHA256SUMS.txt](https://github.com/fhriijrtt/AFile-AI/releases/latest/download/SHA256SUMS.txt)** | Verifikasi SHA-256 | Untuk memastikan keaslian file APK. |

> [!TIP]
> Tidak yakin HP kamu 64-bit atau 32-bit? Coba **arm64** dulu. Kalau gagal terpasang ("aplikasi tidak kompatibel"), pakai **universal** atau **arm32**.

Rilis dibuat otomatis oleh GitHub Actions setiap commit ke `main` yang pesannya diawali `v` (contoh: `v1.0.1 perbaikan`). Riwayat versi ada di tab **[Releases](https://github.com/fhriijrtt/AFile-AI/releases)**.

---

## 🧭 Cara Install di Android

1. Buka berkas `.apk` hasil unduhan. Jika diminta, aktifkan **Izinkan dari sumber ini** untuk browser atau file manager kamu.
2. Ketuk **Install**, lalu buka **Yara AI**.
3. Berikan izin **Akses semua file** saat diminta. Izin ini dibutuhkan agar aplikasi bisa membaca dan merapikan penyimpanan.

> [!NOTE]
> Update ke versi baru cukup dengan memasang APK terbaru di atas aplikasi lama.

---

## 🔑 Mengatur API Key Gemini

Yara AI **tidak membawa API key bawaan**. Tiap pengguna memakai key-nya sendiri:

1. Buat key gratis di **[Google AI Studio](https://aistudio.google.com/apikey)**.
2. Di aplikasi, buka tab **Yara AI**, ketuk ikon ⚙️ **Pengaturan**, lalu tempel key.
3. Ketuk **Simpan**. Key disimpan terenkripsi lewat `flutter_secure_storage`.

---

## 🚀 Cara Pakai Asisten AI

1. Buka tab **Yara AI**, pilih **Folder** yang mau diaudit, lalu tulis perintahmu di kolom *Tulis perintah untuk Yara...*.
2. Tunggu AI menyusun rencana. Tiap aksi punya alasan singkat dalam Bahasa Indonesia.
3. Ketuk **Tinjau & eksekusi**, centang aksi yang kamu setujui, lalu ketuk **Konfirmasi & Eksekusi**.
4. Salah langkah? Buka tab **Riwayat** untuk mengembalikan item.

---

## 🛠️ Build Sendiri

Tidak butuh Flutter di komputermu. Cukup:

1. **Fork** atau salin repo ini ke akun GitHub kamu.
2. Push ke branch `main` dengan pesan commit diawali `v` (contoh: `git commit -m "v1.0.1 rilis pertama"`). Workflow **Build APK** berjalan otomatis (atau jalankan manual lewat **Run workflow**). Commit tanpa awalan `v` tidak memicu build.
3. Setelah selesai, APK muncul di tab **Releases** repo kamu (dan di artifact **AFile-AI-apk**). Tidak ada secret yang perlu diatur.

Workflow membuat Release otomatis, dan men-generate scaffold Android (gradle, ikon) secara otomatis dengan `minSdk 24` dan `targetSdk 34`. Dari repo hanya `AndroidManifest.xml`, `assets/`, dan ikon (`launcher_res/`) yang dipakai.

Mau jalankan lokal?

```bash
flutter create --platforms=android .   # sekali saja, untuk scaffold
flutter pub get
flutter run
```

---

## 🧩 Teknologi & Struktur

| Bagian | Isi |
|---|---|
| **Framework** | Flutter (Dart 3.3+), Material 3 |
| **AI** | Gemini Flash-Lite lewat REST dengan Structured JSON Output (model bisa diganti di Pengaturan AI) |
| **Paket** | `archive`, `crypto`, `http`, `path_provider`, `permission_handler`, `flutter_secure_storage` |
| **CI/CD** | GitHub Actions (Java 17, Flutter stable) |

```
lib/
├── core/       # model & util
├── services/   # scanner, file ops, gemini, riwayat, executor, izin
└── ui/         # halaman: File, AI, Riwayat, Pengaturan
```

---

## 🔒 Tentang Data & Privasi

- **Lokal di perangkat:** Riwayat aksi dan pengaturan disimpan di HP kamu.
- **Yang dikirim ke Gemini:** hanya metadata file (path, ukuran, tanggal, hash duplikat) saat kamu meminta Yara mengaudit penyimpanan. Isi file tidak pernah dikirim.
- **API key:** disimpan terenkripsi di perangkat dan tidak pernah masuk ke repo atau build.

---

<div align="center">
  <sub>Dibuat oleh <a href="https://github.com/fhriijrtt">fhrii</a> &bull; <a href="https://fhaori.vercel.app/">Portofolio</a></sub>
</div>
