-- Run as postgres in SQL Editor after the migration; fixtures are rolled back.
begin;

insert into auth.users (id, aud, role, email, raw_user_meta_data)
values
  ('a576f16a-3d76-4cba-b3cc-62b27214d601', 'authenticated', 'authenticated',
   'neuromove-rls-a@example.invalid', '{"display_name":"RLS fixture A"}'),
  ('a576f16a-3d76-4cba-b3cc-62b27214d602', 'authenticated', 'authenticated',
   'neuromove-rls-b@example.invalid', '{"display_name":"RLS fixture B"}');

set local role authenticated;
select set_config('request.jwt.claim.sub', 'a576f16a-3d76-4cba-b3cc-62b27214d601', true);
do $$ begin
  if (select count(*) from public.neuromove_accounts) <> 1
     or not exists (select 1 from public.neuromove_accounts where display_name = 'RLS fixture A') then
    raise exception 'FAIL: account A cannot read only its own profile';
  end if;
  if has_table_privilege(current_user, 'public.neuromove_accounts', 'INSERT')
     or has_table_privilege(current_user, 'public.neuromove_accounts', 'UPDATE')
     or has_table_privilege(current_user, 'public.neuromove_accounts', 'DELETE') then
    raise exception 'FAIL: authenticated client has write access';
  end if;
end $$;

select set_config('request.jwt.claim.sub', 'a576f16a-3d76-4cba-b3cc-62b27214d602', true);
do $$ begin
  if (select count(*) from public.neuromove_accounts) <> 1
     or not exists (select 1 from public.neuromove_accounts where display_name = 'RLS fixture B') then
    raise exception 'FAIL: account B cannot read only its own profile';
  end if;
end $$;

reset role;
set local role anon;
do $$ begin
  if has_table_privilege(current_user, 'public.neuromove_accounts', 'SELECT')
     or has_table_privilege(current_user, 'public.neuromove_accounts', 'INSERT')
     or has_table_privilege(current_user, 'public.neuromove_accounts', 'UPDATE')
     or has_table_privilege(current_user, 'public.neuromove_accounts', 'DELETE') then
    raise exception 'FAIL: anonymous client has table access';
  end if;
end $$;
reset role;
rollback;

select 'PASS: Auth trigger, owner isolation A/B, no client writes, no anonymous access; fixtures rolled back' as result;
