begin;

create table public.neuromove_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '' check (char_length(display_name) <= 100),
  created_at timestamptz not null default now()
);

alter table public.neuromove_accounts enable row level security;
alter table public.neuromove_accounts force row level security;
revoke all on table public.neuromove_accounts from public, anon, authenticated;
grant select on table public.neuromove_accounts to authenticated;

create policy "Account owner can read own profile"
on public.neuromove_accounts for select to authenticated
using ((select auth.uid()) = user_id);

-- Accounts are created by Auth, not by client-supplied owner IDs.
create function public.create_neuromove_account()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.neuromove_accounts(user_id, display_name)
  values (new.id, left(coalesce(new.raw_user_meta_data ->> 'display_name', ''), 100));
  return new;
end;
$$;

revoke all on function public.create_neuromove_account() from public, anon, authenticated;
create trigger on_neuromove_auth_user_created
after insert on auth.users
for each row execute function public.create_neuromove_account();

insert into public.neuromove_accounts(user_id, display_name)
select id, left(coalesce(raw_user_meta_data ->> 'display_name', ''), 100) from auth.users;

commit;
