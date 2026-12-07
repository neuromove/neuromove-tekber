-- Migrasi 002: Tabel catatan harian caregiver (Create, Read, Delete)
create table if not exists public.caregiver_notes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  note text not null check (char_length(btrim(note)) between 1 and 500),
  created_at timestamptz not null default now()
);

alter table public.caregiver_notes enable row level security;
alter table public.caregiver_notes force row level security;
revoke all on table public.caregiver_notes from public, anon, authenticated;
grant select, insert, delete on table public.caregiver_notes to authenticated;

drop policy if exists "Users can manage own caregiver notes" on public.caregiver_notes;
create policy "Users can manage own caregiver notes"
on public.caregiver_notes for all to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create index if not exists idx_caregiver_notes_user_created
  on public.caregiver_notes (user_id, created_at desc);
