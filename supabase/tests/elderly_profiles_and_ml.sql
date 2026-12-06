-- Run as postgres in Supabase SQL Editor after running schema.sql or migrations; all fixtures are rolled back.
begin;

insert into auth.users (id, aud, role, email, raw_user_meta_data)
values
  ('a576f16a-3d76-4cba-b3cc-62b27214d701', 'authenticated', 'authenticated',
   'neuromove-ml-a@example.invalid', '{"display_name":"ML fixture A"}'),
  ('a576f16a-3d76-4cba-b3cc-62b27214d702', 'authenticated', 'authenticated',
   'neuromove-ml-b@example.invalid', '{"display_name":"ML fixture B"}');

-- Test as Authenticated User A
set local role authenticated;
select set_config('request.jwt.claim.sub', 'a576f16a-3d76-4cba-b3cc-62b27214d701', true);

insert into public.elderly_profiles (
  user_id, full_name,
  age, sex, height_cm, weight_kg,
  exercise_frequency_weekly, muscle_weakness, muscle_atrophy,
  walking_speed_ms, balance_problems, gait_instability,
  adl_score, iadl_score, muscle_tone, coordination,
  fatigue, hypertension, diabetes, heart_disease
) values (
  'a576f16a-3d76-4cba-b3cc-62b27214d701', 'Sari Fixture A',
  64.1, 'Female', 156.7, 68.0,
  0, 0, 0,
  0.78, 0, 0,
  45, 2, 3, 4,
  0, 0, 1, 0
);

do $$
declare
  v_bmi numeric(6,2);
  v_payload jsonb;
  v_schedule_id uuid;
  v_key_count integer;
begin
  select bmi into v_bmi from public.elderly_profiles;
  if v_bmi <> 27.69 then
    raise exception 'FAIL: unexpected computed BMI %, expected 27.69', v_bmi;
  end if;

  v_payload := public.get_my_ml_features_payload();
  select count(*) into v_key_count from jsonb_object_keys(v_payload -> 'features');
  if v_key_count <> 19
     or (v_payload -> 'features' ->> 'Age')::numeric <> 64.1
     or (v_payload -> 'features' ->> 'Sex') <> 'Female'
     or (v_payload -> 'features' ->> 'Diabetes')::integer <> 1 then
    raise exception 'FAIL: get_my_ml_features_payload returned unexpected structure: %', v_payload;
  end if;

  insert into public.activity_predictions (
    user_id, prediction, probabilities, features_snapshot, risk_zone, risk_score
  ) values (
    'a576f16a-3d76-4cba-b3cc-62b27214d701',
    'Low',
    '{"Low":0.999988,"Moderate":0.000011,"High":0.000002}'::jsonb,
    v_payload -> 'features',
    'alert',
    12
  );

  insert into public.weekly_schedules (user_id, week_start, zone, reason, approved)
  values ('a576f16a-3d76-4cba-b3cc-62b27214d701', date '2026-11-16', 'alert', 'Uji jadwal', true)
  returning id into v_schedule_id;

  perform set_config('app.test_schedule_a', v_schedule_id::text, true);

  insert into public.schedule_activities (
    schedule_id, user_id, activity_key, title, duration, day_index
  ) values (
    v_schedule_id, 'a576f16a-3d76-4cba-b3cc-62b27214d701', 'walk', 'Jalan Santai', '10 Menit', 0
  );

  update public.schedule_activities
  set completed = true, completed_at = now()
  where schedule_id = v_schedule_id and day_index = 0 and activity_key = 'walk';
end $$;

-- Switch to Authenticated User B: must see 0 rows of User A and cannot mutate/link
select set_config('request.jwt.claim.sub', 'a576f16a-3d76-4cba-b3cc-62b27214d702', true);

do $$
declare
  v_updated integer;
  v_schedule_a uuid := current_setting('app.test_schedule_a')::uuid;
begin
  if (select count(*) from public.elderly_profiles) <> 0
     or (select count(*) from public.activity_predictions) <> 0
     or (select count(*) from public.weekly_schedules) <> 0
     or (select count(*) from public.schedule_activities) <> 0 then
    raise exception 'FAIL: User B can read User A rows';
  end if;

  if public.get_my_ml_features_payload() is not null then
    raise exception 'FAIL: get_my_ml_features_payload leaked data to User B';
  end if;

  update public.elderly_profiles
  set full_name = 'Hacked'
  where user_id = 'a576f16a-3d76-4cba-b3cc-62b27214d701';
  get diagnostics v_updated = row_count;
  if v_updated <> 0 then
    raise exception 'FAIL: User B updated User A profile';
  end if;

  begin
    insert into public.schedule_activities (
      schedule_id, user_id, activity_key, title, duration, day_index
    ) values (
      v_schedule_a, 'a576f16a-3d76-4cba-b3cc-62b27214d702', 'hack', 'Hack', '1 Menit', 0
    );
    raise exception 'FAIL: User B linked activity to foreign schedule_id';
  exception when foreign_key_violation then
    null;
  end;
end $$;

-- Check anonymous role has zero table/function privileges
reset role;
set local role anon;
do $$ begin
  if has_table_privilege(current_user, 'public.elderly_profiles', 'SELECT')
     or has_table_privilege(current_user, 'public.elderly_profiles', 'INSERT')
     or has_table_privilege(current_user, 'public.activity_predictions', 'SELECT')
     or has_table_privilege(current_user, 'public.weekly_schedules', 'SELECT')
     or has_table_privilege(current_user, 'public.schedule_activities', 'SELECT')
     or has_function_privilege(current_user, 'public.get_my_ml_features_payload()', 'EXECUTE') then
    raise exception 'FAIL: anonymous client has access to protected tables or RPC';
  end if;
end $$;

reset role;
rollback;

select 'PASS: 19-feature profile, auto BMI, ML payload RPC, owner isolation A/B, and anon denial verified; fixtures rolled back' as result;
