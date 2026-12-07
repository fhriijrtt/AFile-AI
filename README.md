<div align="center">
  <h1>📁 AFile AI</h1>
  <p><b>File manager Android bergaya ZArchiver, dilengkapi asisten AI Gemini untuk mengaudit dan merapikan penyimpanan HP.</b></p>

  [![Build APK](https://img.shields.io/github/actions/workflow/status/fhriijrtt/AFile-AI/build_apk.yml?branch=main&label=Build%20APK&style=for-the-badge&logo=githubactions&logoColor=white)](https://github.com/fhriijrtt/AFile-AI/actions/workflows/build_apk.yml)
  [![Android](https://img.shields.io/badge/Android-7.0%2B-3DDC84.svg?style=for-the-badge&logo=android&logoColor=white)](#-cara-install-di-android)
  [![Flutter](https://img.shields.io/badge/Flutter-Dart-02569B.svg?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
  [![Gemini](https://img.shields.io/badge/Gemini-2.5%20Flash--Lite-8E75B2.svg?style=for-the-badge&logo=googlegemini&logoColor=white)](https://aistudio.google.com/apikey)

  <br>

  **[📥 Unduh APK (Actions)](https://github.com/fhriijrtt/AFile-AI/actions/workflows/build_apk.yml)** &bull; **[🔑 Dapatkan API Key Gemini](https://aistudio.google.com/apikey)** &bull; **[👤 Portofolio fhrii](https://fhaori.vercel.app/)**
</div>

---

## ✨ Fitur Utama

| Fitur | Keterangan |
|---|---|
| 🗂️ **File Explorer** | Jelajahi penyimpanan internal dan SD card. Salin, potong, tempel, ubah nama, dan hapus dalam satu tampilan. |
| 🗜️ **ZIP & Ekstrak** | Kompres file atau folder ke ZIP, dan ekstrak arsip langsung dari explorer. |
| 🤖 **Asisten AI** | Pindai penyimpanan, lalu AI menyusun rencana rapi-rapi: kelompokkan file coding, foto, dan video ke folder `Rapi/`. |
| 🔍 **Deteksi Duplikat** | File identik dikenali lewat hash MD5. AI hanya menyisakan satu salinan di tiap grup. |
| ✅ **Konfirmasi Dulu** | Semua aksi AI (pindah, hapus, buat folder) tampil sebagai daftar. Kamu pilih mana yang dijalankan. |
| ♻️ **Sampah & Riwayat** | Hapus berarti dipindah ke Sampah internal, jadi masih bisa dikembalikan lewat tab **Riwayat**. |
| 🔐 **API Key Pribadi** | Key Gemini milik kamu sendiri, disimpan terenkripsi di perangkat. Tidak ada secret di repo atau build. |

> [!IMPORTANT]
> AI **hanya menerima metadata** (path, ukuran, tanggal), bukan isi file. Dokumen, foto, dan kode yang unik tidak akan dihapus. AI hanya boleh menghapus duplikat MD5 identik dan sampah yang jelas (`.tmp`, `.log`, `.cache`, file 0 byte).

---

## 📲 Unduh

Repo ini membangun APK otomatis lewat GitHub Actions:

1. Buka tab **[Actions](https://github.com/fhriijrtt/AFile-AI/actions/workflows/build_apk.yml)**, lalu pilih run **Build APK** yang paling baru dan berhasil.
2. Gulir ke bagian **Artifacts**, lalu unduh **AFile-AI-apk** (login GitHub diperlukan untuk mengunduh artifact).
3. Ekstrak ZIP-nya dan pilih APK yang sesuai:

| Berkas APK | Arsitektur | Rekomendasi |
|---|---|---|
| **`app-arm64-v8a-release.apk`** | ARM 64-bit | ⭐ **Direkomendasikan** untuk hampir semua HP Android modern. |
| `app-armeabi-v7a-release.apk` | ARM 32-bit | Untuk HP Android lama. |
| `app-x86_64-release.apk` | x86 64-bit | Untuk emulator PC atau Chromebook. |

> [!TIP]
> Tidak yakin HP kamu 64-bit atau 32-bit? Coba **arm64-v8a** dulu. Kalau gagal terpasang ("aplikasi tidak kompatibel"), pakai **armeabi-v7a**.

---

## 🧭 Cara Install di Android

1. Buka berkas `.apk` hasil unduhan. Jika diminta, aktifkan **Izinkan dari sumber ini** untuk browser atau file manager kamu.
2. Ketuk **Install**, lalu buka **AFile AI**.
3. Berikan izin **Akses semua file** saat diminta. Izin ini dibutuhkan agar aplikasi bisa membaca dan merapikan penyimpanan.

> [!NOTE]
> Update ke versi baru cukup dengan memasang APK terbaru di atas aplikasi lama.

---

## 🔑 Mengatur API Key Gemini

AFile AI **tidak membawa API key bawaan**. Tiap pengguna memakai key-nya sendiri:

1. Buat key gratis di **[Google AI Studio](https://aistudio.google.com/apikey)**.
2. Di aplikasi, buka tab **AI**, ketuk ikon ⚙️ **Pengaturan**, lalu tempel key.
3. Ketuk **Simpan**. Key disimpan terenkripsi lewat `flutter_secure_storage`.

---

## 🚀 Cara Pakai Asisten AI

1. Buka tab **AI**, pilih lokasi yang mau dipindai, lalu ketuk **Scan & Audit dengan AI**.
2. Tunggu AI menyusun rencana. Tiap aksi punya alasan singkat dalam Bahasa Indonesia.
3. Centang aksi yang kamu setujui, lalu ketuk **Konfirmasi & Eksekusi**.
4. Salah langkah? Buka tab **Riwayat** untuk mengembalikan item.

---

## 🛠️ Build Sendiri

Tidak butuh Flutter di komputermu. Cukup:

1. **Fork** atau salin repo ini ke akun GitHub kamu.
2. Push ke branch `main`. Workflow **Build APK** berjalan otomatis (atau jalankan manual lewat **Run workflow**).
3. Unduh artifact **AFile-AI-apk** setelah selesai. Tidak ada secret yang perlu diatur.

Workflow men-generate scaffold Android (gradle, ikon) secara otomatis dengan `minSdk 24` dan `targetSdk 34`. Dari repo hanya `AndroidManifest.xml` yang dipakai.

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
| **AI** | Gemini 2.5 Flash-Lite lewat REST dengan Structured JSON Output |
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
- **Yang dikirim ke Gemini:** hanya metadata file (path, ukuran, tanggal, hash duplikat) saat kamu menjalankan **Scan & Audit dengan AI**. Isi file tidak pernah dikirim.
- **API key:** disimpan terenkripsi di perangkat dan tidak pernah masuk ke repo atau build.

---

<div align="center">
  <sub>Dibuat oleh <a href="https://github.com/fhriijrtt">fhrii</a> &bull; <a href="https://fhaori.vercel.app/">Portofolio</a></sub>
</div>
