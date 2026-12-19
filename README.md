# NeuroMove

**Aplikasi Pendamping Aktivitas Fisik Aman dan Pemantauan Kesehatan Fisik-Kognitif Lansia Berbasis AI dan Aturan Klinis**

Proyek Akhir Mata Kuliah **Teknologi Berkembang** (Semester 5) — dibangun dengan Flutter, Supabase (Auth & PostgreSQL + RLS), serta layanan inferensi Machine Learning berbasis FastAPI di Render.

> **Catatan Keselamatan (Non-Diagnostik):** NeuroMove bukan alat diagnosis medis dan tidak menggantikan pemeriksaan dokter. Keputusan zona risiko, penahanan latihan (*Hard Gate* medis), dan penyusunan jadwal 7 hari dikendalikan oleh aturan klinis baku di perangkat. Output model AI bersifat wawasan pendukung tingkat aktivitas dan hanya dikirim setelah persetujuan eksplisit pengguna.

---

## Tim Pengembang

| No | Nama | NRP | Username GitHub | Modul Utama |
| :---: | :--- | :--- | :--- | :--- |
| 1 | Rafif Taqiy Gantari | `5026241082` | [@RafifGantari](https://github.com/RafifGantari) | Auth & Onboarding, Integrasi Backend & AI, Ekspor PDF, Hapus Data Profil, Catatan Caregiver |
| 2 | Akhtar Ibrahim | `5026241147` | [@akhtarIbrahim](https://github.com/akhtarIbrahim) | Checklist 7 Hari, Monitor Caregiver, Insight Aktivitas AI, Asisten AI Chat |
| 3 | Ida Bagus Putu Dharma Yudhana | `5026241195` | [@tyr3x74](https://github.com/tyr3x74) | Fondasi UI & Tema Ramah Lansia, Beranda Dinamis, Proyek & Skema Supabase |
| 4 | Benedictus Nicholas Christian | `5026241187` | [@BenedictusNC](https://github.com/BenedictusNC) | Asesmen Risiko Klinis, Peringatan Dini, Halaman Rujukan Medis, Laporan 4 Minggu |
| 5 | Ahmad 'Aaqila Akbar | `5026241128` | [@aqil-akbar](https://github.com/aqil-akbar) | Draf Jadwal Rekomendasi, Penukaran Aktivitas, Jadwal Latihan 7 Hari |
| 6 | Muhammad Hanifiansyah | `5026241136` | [@hanifiansyah1107-afk](https://github.com/hanifiansyah1107-afk) | Formulir Biodata, Profil Kesehatan Lansia (19 Indikator), Validasi Input |

---

## Fitur Utama

- **Autentikasi & Akun (Supabase Auth PKCE):** Masuk, daftar akun baru, pemulihan kata sandi via email, dan halaman akun dengan fitur keluar sesi (`Keluar dari akun`).
- **Profil Kesehatan Lansia:** Input identitas, tinggi/berat badan (kalkulasi IMT otomatis), skor skrining MMSE & GDS-15, tekanan darah, kondisi khusus, 14 indikator kemampuan fisik, serta tombol **Hapus Data Profil**.
- **Skoring Risiko & 4 *Hard Gate* Medis:** Pemetaan otomatis ke **Zona Aman**, **Zona Awas**, atau **Zona Rujuk** langsung di perangkat (*offline-ready*). Latihan otomatis ditahan apabila ditemukan tanda bahaya (GDS-15 > 10, tekanan darah > 160/100 mmHg, jatuh ≥ 2× dalam setahun, atau operasi/patah tulang < 3 bulan).
- **Insight Aktivitas AI (*Opt-in*):** Prediksi kategori tingkat aktivitas fisik (*Rendah*, *Sedang*, *Tinggi*) menggunakan model **Gradient Boosting** (dataset sintetis NDCTD-45K) via REST API HTTPS di Render dengan dialog persetujuan privasi terpisah.
- **Draf & Jadwal Latihan Adaptif 7 Hari:** Rekomendasi latihan harian ramah lansia yang dapat ditinjau, ditukar jenis gerakannya, dan disetujui oleh pendamping sebelum aktif.
- **Daftar Centang & Monitor Caregiver:** Pelacakan progres harian, persentase kepatuhan mingguan, peringatan dini penurunan kondisi, serta **Catatan Harian Caregiver (Create, Read, Delete)** yang tersinkronisasi ke Supabase.
- **Laporan 4 Minggu & Ekspor PDF:** Ringkasan perkembangan dan unduh laporan PDF berukuran A4 langsung ke perangkat.
- **Asisten Obrolan Terkendali Aturan:** Tanya jawab lokal berbasis data tersimpan pengguna dengan prioritas arahan keselamatan darurat.
- **Aksesibilitas Ramah Lansia:** Palet kontras tinggi, tombol berukuran besar, serta tata letak responsif hingga perbesaran huruf 2×.

---

## Arsitektur & Teknologi

| Lapisan | Teknologi | Peran |
| :--- | :--- | :--- |
| **Mobile Client** | Flutter, Dart (`sdk: ^3.10.4`), Riverpod | Antarmuka lintas platform, *rule-based assessment engine*, penjadwalan adaptif, penyimpanan lokal (`SharedPreferences`), ekspor PDF |
| **Auth & Database** | Supabase (Auth PKCE, PostgreSQL + RLS) | Autentikasi pengguna, isolasi data tingkat baris (*Row-Level Security*), penyimpanan skema 6 tabel |
| **ML Inference API** | FastAPI (Python), Render | Layanan HTTPS `POST /predict` berbasis model *Gradient Boosting* untuk klasifikasi tingkat aktivitas fisik |

### Skema Basis Data (Supabase PostgreSQL)

Skema lengkap tersedia di [`supabase/schema.sql`](supabase/schema.sql) dengan 6 tabel utama yang dilindungi RLS:

- `neuromove_accounts` — Metadata akun pengguna (otomatis dibuat via trigger `auth.users`).
- `elderly_profiles` — Profil lansia dan 19 indikator fitur ML (dengan kolom `bmi` terhitung otomatis).
- `activity_predictions` — Riwayat hasil prediksi tingkat aktivitas fisik dari API ML.
- `weekly_schedules` — Jadwal latihan mingguan beserta zona risiko dan status persetujuan.
- `schedule_activities` — Rincian aktivitas harian Senin–Minggu dan status penyelesaian.
- `caregiver_notes` — Catatan harian pendamping (*Create, Read, Delete* tersinkronisasi langsung dengan aplikasi).

---

## Struktur Proyek

```text
neuromove-tekber/
├── assets/                 # Font ramah lansia, ikon, dan aset ilustrasi
├── config/                 # Contoh konfigurasi JSON Supabase
├── lib/
│   ├── app/                # Konfigurasi aplikasi, router, dan tema
│   ├── core/               # Konfigurasi environment (Supabase & ML API) dan utilitas
│   ├── features/           # Modul layar (auth, home, profile, assessment, schedule, report, caregiver, ai_chat)
│   └── shared/             # Model data, state Riverpod, dan layanan bersama
├── supabase/
│   ├── migrations/         # Migrasi SQL bertahap
│   ├── tests/              # Skrip pengujian SQL/RLS
│   ├── README.md           # Panduan setup Supabase
│   └── schema.sql          # Skema lengkap idempoten (6 tabel + RLS)
├── test/                   # Unit test dan widget test otomatis
├── .env.example            # Templat variabel environment
└── pubspec.yaml            # Daftar dependensi Flutter
```

---

## Cara Menjalankan Proyek

### 1. Prasyarat
- Flutter SDK (Dart `^3.10.4`)
- Emulator Android atau perangkat fisik
- Proyek [Supabase](https://supabase.com/) (opsional untuk mode cloud; aplikasi tetap memiliki dukungan inti lokal)

### 2. Instalasi & Konfigurasi
```bash
git clone https://github.com/neuromove/neuromove-tekber.git
cd neuromove-tekber
flutter pub get
```

Salin berkas `.env.example` menjadi `.env`, lalu isi kredensial proyek Anda (**jangan commit berkas `.env`**):

```env
SUPABASE_URL="https://<project-ref>.supabase.co"
SUPABASE_PUBLISHABLE_KEY="<publishable-key>"
ML_API_URL="https://<render-api-url>"
ML_API_KEY=""
AI_API_URL=""
AI_API_KEY=""
```

### 3. Setup Basis Data Supabase
Jalankan seluruh isi [`supabase/schema.sql`](supabase/schema.sql) pada **SQL Editor** di dashboard Supabase Anda (panduan rinci tersedia di [`supabase/README.md`](supabase/README.md)).

### 4. Menjalankan Aplikasi
Pastikan emulator menyala (misalnya `flutter emulators --launch <emulator_id>`), lalu jalankan dengan flag `--dart-define-from-file=.env` agar konfigurasi Supabase dan API ML dimuat:

```bash
flutter run --dart-define-from-file=.env
```

*(Gunakan `-d <device_id>` apabila lebih dari satu perangkat terhubung, misalnya `-d emulator-5554`.)*

---

## Pengujian & Analisis Statis

```bash
flutter analyze --no-fatal-infos
flutter test
```

Seluruh **54 pengujian otomatis** (unit test, widget test, validasi form, alur auth, asesmen, jadwal, catatan caregiver, dan ketahanan tata letak huruf besar) berjalan tanpa error.

---

## Keamanan & Privasi

- **Minimisasi Data:** Fitur Insight AI hanya mengirim 19 indikator numerik/kategorikal non-identitas ke server ML setelah pengguna menekan **Setuju, kirim**. Nama lengkap, email, tanggal lahir mentah, tekanan darah, dan skor MMSE tidak pernah dikirim ke server ML.
- **Autentikasi & Isolasi Data:** Menggunakan alur PKCE Supabase Auth dan kebijakan *Row-Level Security* (RLS) sehingga setiap akun hanya dapat mengakses datanya sendiri.
- **Pengelolaan Konfigurasi:** Seluruh URL dan kunci layanan dimuat melalui variabel environment (`.env`, masuk dalam `.gitignore`) dan tidak ditanam di dalam kode sumber.
