-- Migrasi 003: izinkan caregiver mengubah catatan miliknya sendiri (RLS 002 tetap berlaku)
grant update (note) on table public.caregiver_notes to authenticated;
