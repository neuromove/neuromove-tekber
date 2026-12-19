# NeuroMove

Aplikasi pendamping aktivitas fisik aman dan pemantauan kesehatan fisik-kognitif lansia berbasis aturan klinis dan kecerdasan buatan (Flutter + Supabase + FastAPI Render).

## Anggota Kelompok (Nama - NRP - Username GitHub)

| No | Nama | NRP | Username GitHub |
| :--- | :--- | :--- | :--- |
| 1 | Rafif Taqiy Gantari | 5026241082 | @RafifGantari |
| 2 | Akhtar Ibrahim | 5026241147 | @akhtarIbrahim |
| 3 | Ida Bagus Putu Dharma Yudhana | 5026241195 | @tyr3x74 |
| 4 | Benedictus Nicholas Christian | 5026241187 | @BenedictusNC |
| 5 | Ahmad 'Aaqila Akbar | 5026241128 | @aqil-akbar |
| 6 | Muhammad Hanifiansyah | 5026241136 | @hanifiansyah1107-afk |

## Menjalankan Aplikasi

1. Pastikan file `.env` berisi konfigurasi `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, dan `ML_API_URL`.
2. Jalankan migrasi SQL pada folder `supabase/schema.sql` di Supabase SQL Editor.
3. Jalankan aplikasi Flutter:
   ```bash
   flutter pub get
   flutter run --dart-define-from-file=.env
   ```

## Pengujian

```bash
flutter analyze --no-fatal-infos
flutter test
```
