# Setup Supabase NeuroMove — tahap Auth

Tahap ini menambahkan Auth email/password dan tabel profil akun `neuromove_accounts`.
Profil kesehatan, hasil asesmen, jadwal, dan checklist **masih lokal**, dipisahkan
dengan ID akun. Tidak ada unggahan data kesehatan atau akses caregiver lintas akun.
Data mode lokal lama tetap terpisah dan tidak diimpor otomatis.

## 1. Amankan API key

- Rotasi/nonaktifkan legacy service-role key yang pernah terekspos. Membuat
  publishable key baru saja tidak mencabut legacy key tersebut.
- Flutter hanya menerima publishable key `sb_publishable_...`.
- Jangan masukkan service-role/secret key, password database, atau token admin ke
  aplikasi, konfigurasi, chat, maupun Git.

## 2. Jalankan migrasi di proyek yang benar

Dashboard proyek: https://supabase.com/dashboard/project/fbzvavtpcoryaanefiyt

Login sendiri ke dashboard, buka SQL Editor, lalu jalankan isi
`migrations/20261016000100_auth_accounts.sql` **sekali**.

Proyek NeuroMove di atas sudah dimigrasikan pada 16 Oktober 2026; jangan jalankan
ulang migrasi tersebut di proyek yang sama. Langkah ini untuk proyek baru.

Migrasi berjalan dalam transaksi dan hanya membuat tabel, fungsi, serta trigger
NeuroMove. Pengguna Auth yang sudah ada mendapat profil akun melalui backfill.
Jika objek dengan nama yang sama sudah ada, migrasi berhenti tanpa menimpanya.
Jangan mengubah migrasi ini menjadi DROP/CASCADE untuk mengatasi konflik nama.

Tabel hanya dapat dibaca pemilik akun melalui RLS. Klien `anon` tidak mendapat
akses tabel; klien `authenticated` hanya SELECT, bukan INSERT/UPDATE/DELETE.
Profil akun dibuat trigger Auth dengan `user_id = new.id`, bukan ID kiriman klien.
Nama akun berasal dari metadata pendaftaran, bukan peran/izin akses.

Verifikasi konfigurasi melalui SQL Editor:

```sql
select schemaname, tablename, rowsecurity
from pg_tables where schemaname = 'public' and tablename = 'neuromove_accounts';

select policyname, roles, cmd, qual
from pg_policies where schemaname = 'public' and tablename = 'neuromove_accounts';

select grantee, privilege_type
from information_schema.role_table_grants
where table_schema = 'public' and table_name = 'neuromove_accounts';
```

Jangan menonaktifkan RLS untuk mengatasi error. Auth gate tidak membuka aplikasi
sebelum profil akun berhasil dimuat. Jika tabel belum tersedia, tampilkan error
dan jalankan migrasi, bukan memakai service-role key di klien.

## 3. Konfigurasi Flutter

Salin `config/supabase.example.json` ke `config/supabase.local.json` dan isi URL
serta publishable key. File `.local.json` diabaikan Git. Publishable key memang
akan terlihat dalam aplikasi hasil build; keamanan data bergantung pada Auth,
grants, dan RLS, bukan menyembunyikan key tersebut.

```powershell
flutter pub get
flutter run --dart-define-from-file=config/supabase.local.json
flutter build apk --release --dart-define-from-file=config/supabase.local.json
```

VS Code: pilih launch configuration **NeuroMove - Supabase**, lalu F5.
`flutter run` tanpa konfigurasi tetap menjalankan mode lokal; launch configuration
**NeuroMove - Lokal** juga mempertahankan perilaku tersebut.

## 4. Uji akun sendiri

Email provider harus aktif dan konfirmasi email tetap diaktifkan. Android/iOS
memakai PKCE dan callback khusus `com.neuromove.neuromove://auth-callback`.
Callback ini sudah ditambahkan ke allowlist proyek dengan persetujuan pemilik.
Jangan menggantinya dengan wildcard. Skema Android dan iOS terdaftar di manifest;
handler bawaan Flutter dimatikan agar tidak bertabrakan dengan Supabase/app_links.
SDK hanya menerima tujuan callback yang tepat, kode PKCE, atau error verifikasi,
bukan token bearer dari implicit flow. Untuk rilis publik, pertimbangkan verified
HTTPS App Links/Universal Links dengan domain milik sendiri.

Uji manual dengan email sendiri, tanpa data kesehatan nyata:

1. Pilih **NeuroMove - Supabase** di VS Code lalu F5 pada emulator/HP.
2. Daftar dan buka email konfirmasi pada perangkat yang sama. Setelah berhasil,
   aplikasi masuk ke Beranda; jika belum, masuk manual dengan email/kata sandi.
3. Keluar melalui menu Akun. Masuk lagi dan pastikan data lokal akun tetap ada.
4. Pilih **Lupa kata sandi?**, masukkan email, lalu kirim satu permintaan.
5. Buka tautan terbaru pada perangkat yang meminta pemulihan. Isi kata sandi baru
   dua kali, simpan, pilih **Masuk kembali**, lalu uji kata sandi baru.
6. Uji tautan yang sudah digunakan/kedaluwarsa: aplikasi harus memberi pesan aman,
   menyediakan tombol kembali, dan tidak menampilkan detail respons/token.

PKCE memerlukan verifier yang tersimpan pada perangkat yang memulai permintaan.
Jangan menghapus data/uninstall aplikasi sebelum membuka tautan. Jika verifier
hilang atau permintaan tertimpa tautan lebih baru, minta tautan baru dari aplikasi.
Sesi recovery tetap berada di form reset saat password diperbarui, bukan langsung
dianggap login biasa. Membatalkan recovery mengeluarkan sesi lokal.

Callback native ditargetkan untuk Android/iOS; tombol permintaan pemulihan tidak
ditampilkan di web/desktop karena belum memiliki redirect deployment dan verifikasi
end-to-end. SDK tetap mengelola login email/password.

Proyek saat verifikasi masih memakai pengiriman email bawaan, bukan SMTP kustom.
Layanan bawaan membatasi penerima ke anggota tim proyek dan memiliki rate limit
rendah; jangan pakai untuk pengguna umum. Sebelum rilis, siapkan SMTP transaksional,
domain pengirim terverifikasi, konfigurasi rate limit, dan uji pengiriman nyata.
Jangan mengirim credential SMTP di chat atau memasukkannya ke Flutter/Git.

Setelah masuk, menu **Akun** pada Beranda menampilkan nama/email dan tombol keluar
dari perangkat ini. Data kesehatan akun lain atau mode lokal tidak boleh muncul.
Jangan menggunakan data kesehatan nyata untuk uji awal.

## Batasan yang sengaja belum ditambahkan

- Sinkronisasi data kesehatan, jadwal, kepatuhan, dan dokumen.
- Relasi/undangan caregiver lintas akun.
- Enkripsi data lokal dan secure token storage tambahan.
- Validasi klinis aturan skor; engine tetap rule-based lokal.

Uji unit memakai respons HTTP tiruan, bukan membuat akun/email uji di server.
Uji database dapat diulang lewat `tests/auth_accounts.sql` sebagai `postgres`
di SQL Editor. Skrip membuat dua identitas sementara tanpa password/email keluar,
menguji trigger profil, isolasi pemilik A/B, larangan tulis klien, serta larangan
akses anonim; seluruh fixture dibatalkan dengan ROLLBACK. Jika tes gagal,
jangan COMMIT; jalankan ROLLBACK sebelum memperbaiki penyebabnya.

Verifikasi proyek `fbzvavtpcoryaanefiyt`, 16 Oktober 2026:

- Migrasi Auth/profil akun berhasil dijalankan lewat dashboard.
- Uji SQL dua identitas di atas lulus; tidak menyimpan akun uji permanen.
- REST tanpa login menggunakan publishable key ditolak HTTP 401 / kode 42501.
- Callback mobile terdaftar; intent Android membuka aplikasi dan menampilkan
  pesan aman untuk error verifikasi buatan di emulator.
- Tes Auth HTTP tiruan mencakup PKCE recovery sebelum/sesudah gate terpasang,
  validasi/password tidak cocok, error server, rate limit, dan kembali ke login.
- Daftar, konfirmasi email, dan login nyata dari aplikasi belum diuji.
- Rotasi/nonaktifkan service-role key yang terekspos tetap harus dilakukan pemilik.

Verifikasi aplikasi, 17 Oktober 2026: 76 tes unit/widget/golden lulus, analisis
Flutter bersih, APK debug dengan konfigurasi Supabase berhasil dibangun dan
dijalankan di emulator Android. Animasi tab menjaga state, form tidak dibuat
ulang saat transisi, dan reduced motion mematikan animasi masuk/progres.
iOS baru dikonfigurasi; build/perangkat iOS dan pengiriman email nyata belum diuji.

Rujukan: [API keys](https://supabase.com/docs/guides/getting-started/api-keys),
[Flutter Auth](https://supabase.com/docs/guides/getting-started/tutorials/with-flutter),
[RLS](https://supabase.com/docs/guides/database/postgres/row-level-security),
[Password reset](https://supabase.com/docs/reference/dart/auth-resetpasswordforemail),
[SMTP](https://supabase.com/docs/guides/auth/auth-smtp).
