-- Migrasi 004: sinkronisasi profil. Profil belum lengkap boleh tersimpan.
alter table public.elderly_profiles add column if not exists payload jsonb;
alter table public.elderly_profiles alter column age drop not null;
alter table public.elderly_profiles alter column sex drop not null;
alter table public.elderly_profiles alter column height_cm drop not null;
alter table public.elderly_profiles alter column weight_kg drop not null;
