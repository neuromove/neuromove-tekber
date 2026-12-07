-- Migration: Elderly 19-feature ML profiles, activity predictions, and weekly schedules
-- Target: Supabase Postgres

begin;

-- Shared updated_at trigger function
create function public.set_updated_at()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  new.updated_at := pg_catalog.now();
  return new;
end;
$$;

revoke all on function public.set_updated_at() from public, anon;

-- 1. Elderly Profiles (Nama Lengkap + 19 fitur ML; BMI dihitung otomatis)
create table public.elderly_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null check (char_length(btrim(full_name)) between 1 and 150),

  -- Fitur demografi & antropometri (5 fitur)
  age numeric(5,2) not null check (age > 0 and age <= 130),
  sex text not null check (sex in ('Male', 'Female')),
  height_cm numeric(5,2) not null check (height_cm > 0 and height_cm <= 300),
  weight_kg numeric(5,2) not null check (weight_kg > 0 and weight_kg <= 500),
  bmi numeric(6,2) generated always as (
    round((weight_kg / ((height_cm / 100.0) * (height_cm / 100.0)))::numeric, 2)
  ) stored,

  -- Fitur aktivitas, fungsional, dan komorbiditas (14 fitur)
  exercise_frequency_weekly integer not null default 0 check (exercise_frequency_weekly >= 0),
  muscle_weakness smallint not null default 0 check (muscle_weakness in (0, 1)),
  muscle_atrophy smallint not null default 0 check (muscle_atrophy in (0, 1)),
  walking_speed_ms numeric(5,2) not null default 0 check (walking_speed_ms >= 0),
  balance_problems smallint not null default 0 check (balance_problems in (0, 1)),
  gait_instability smallint not null default 0 check (gait_instability in (0, 1)),
  adl_score integer not null default 0 check (adl_score >= 0),
  iadl_score integer not null default 0 check (iadl_score >= 0),
  muscle_tone integer not null default 0 check (muscle_tone >= 0),
  coordination integer not null default 0 check (coordination >= 0),
  fatigue smallint not null default 0 check (fatigue in (0, 1)),
  hypertension smallint not null default 0 check (hypertension in (0, 1)),
  diabetes smallint not null default 0 check (diabetes in (0, 1)),
  heart_disease smallint not null default 0 check (heart_disease in (0, 1)),

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger set_elderly_profiles_updated_at
before update on public.elderly_profiles
for each row execute function public.set_updated_at();

alter table public.elderly_profiles enable row level security;
alter table public.elderly_profiles force row level security;
revoke all on table public.elderly_profiles from public, anon, authenticated;
grant select, insert, update, delete on table public.elderly_profiles to authenticated;

create policy "Users can view own elderly profile"
on public.elderly_profiles for select to authenticated
using ((select auth.uid()) = user_id);

create policy "Users can insert own elderly profile"
on public.elderly_profiles for insert to authenticated
with check ((select auth.uid()) = user_id);

create policy "Users can update own elderly profile"
on public.elderly_profiles for update to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy "Users can delete own elderly profile"
on public.elderly_profiles for delete to authenticated
using ((select auth.uid()) = user_id);

-- 2. Activity Predictions (riwayat prediksi Physical_Activity_Level dari model ML)
create table public.activity_predictions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  prediction text not null check (prediction in ('Low', 'Moderate', 'High')),
  target text not null default 'Physical_Activity_Level'
    check (target = 'Physical_Activity_Level'),
  model_name text not null default 'Gradient Boosting',
  probabilities jsonb,
  features_snapshot jsonb not null,
  risk_zone text check (risk_zone in ('safe', 'alert', 'referral')),
  risk_score integer check (risk_score is null or (risk_score >= 0 and risk_score <= 30)),
  created_at timestamptz not null default now()
);

create index idx_activity_predictions_user_created
  on public.activity_predictions (user_id, created_at desc);

alter table public.activity_predictions enable row level security;
alter table public.activity_predictions force row level security;
revoke all on table public.activity_predictions from public, anon, authenticated;
grant select, insert, delete on table public.activity_predictions to authenticated;

create policy "Users can view own activity predictions"
on public.activity_predictions for select to authenticated
using ((select auth.uid()) = user_id);

create policy "Users can insert own activity predictions"
on public.activity_predictions for insert to authenticated
with check ((select auth.uid()) = user_id);

create policy "Users can delete own activity predictions"
on public.activity_predictions for delete to authenticated
using ((select auth.uid()) = user_id);

-- 3. Weekly Schedules (jadwal latihan 7 hari per akun)
create table public.weekly_schedules (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  week_start date not null,
  zone text not null check (zone in ('safe', 'alert', 'referral')),
  reason text not null default '',
  approved boolean not null default false,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, week_start),
  unique (id, user_id)
);

create index idx_weekly_schedules_user_week
  on public.weekly_schedules (user_id, week_start desc);

create trigger set_weekly_schedules_updated_at
before update on public.weekly_schedules
for each row execute function public.set_updated_at();

alter table public.weekly_schedules enable row level security;
alter table public.weekly_schedules force row level security;
revoke all on table public.weekly_schedules from public, anon, authenticated;
grant select, insert, update, delete on table public.weekly_schedules to authenticated;

create policy "Users can view own weekly schedules"
on public.weekly_schedules for select to authenticated
using ((select auth.uid()) = user_id);

create policy "Users can insert own weekly schedules"
on public.weekly_schedules for insert to authenticated
with check ((select auth.uid()) = user_id);

create policy "Users can update own weekly schedules"
on public.weekly_schedules for update to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy "Users can delete own weekly schedules"
on public.weekly_schedules for delete to authenticated
using ((select auth.uid()) = user_id);

-- 4. Schedule Activities (checklist latihan harian pada jadwal mingguan)
create table public.schedule_activities (
  id uuid primary key default gen_random_uuid(),
  schedule_id uuid not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  activity_key text not null,
  title text not null,
  duration text not null,
  image_asset text not null default '',
  day_index smallint not null check (day_index between 0 and 6),
  reason text not null default '',
  completed boolean not null default false,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (schedule_id, day_index, activity_key),
  foreign key (schedule_id, user_id)
    references public.weekly_schedules (id, user_id)
    on delete cascade
);

create index idx_schedule_activities_schedule
  on public.schedule_activities (schedule_id, day_index);

create index idx_schedule_activities_user
  on public.schedule_activities (user_id, day_index);

create trigger set_schedule_activities_updated_at
before update on public.schedule_activities
for each row execute function public.set_updated_at();

alter table public.schedule_activities enable row level security;
alter table public.schedule_activities force row level security;
revoke all on table public.schedule_activities from public, anon, authenticated;
grant select, insert, update, delete on table public.schedule_activities to authenticated;

create policy "Users can view own schedule activities"
on public.schedule_activities for select to authenticated
using ((select auth.uid()) = user_id);

create policy "Users can insert own schedule activities"
on public.schedule_activities for insert to authenticated
with check ((select auth.uid()) = user_id);

create policy "Users can update own schedule activities"
on public.schedule_activities for update to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy "Users can delete own schedule activities"
on public.schedule_activities for delete to authenticated
using ((select auth.uid()) = user_id);

-- 5. Helper RPC untuk membentuk payload JSON {"features": {...}} sesuai API model ML
create function public.get_my_ml_features_payload()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select pg_catalog.jsonb_build_object(
    'features',
    pg_catalog.jsonb_build_object(
      'Age', p.age,
      'Sex', p.sex,
      'Height', p.height_cm,
      'Weight', p.weight_kg,
      'BMI', p.bmi,
      'Exercise_Frequency_Weekly', p.exercise_frequency_weekly,
      'Muscle_Weakness', p.muscle_weakness,
      'Muscle_Atrophy', p.muscle_atrophy,
      'Walking_Speed_ms', p.walking_speed_ms,
      'Balance_Problems', p.balance_problems,
      'Gait_Instability', p.gait_instability,
      'ADL_Score', p.adl_score,
      'IADL_Score', p.iadl_score,
      'Muscle_Tone', p.muscle_tone,
      'Coordination', p.coordination,
      'Fatigue', p.fatigue,
      'Hypertension', p.hypertension,
      'Diabetes', p.diabetes,
      'Heart_Disease', p.heart_disease
    )
  )
  from public.elderly_profiles p
  where p.user_id = (select auth.uid());
$$;

revoke all on function public.get_my_ml_features_payload() from public, anon;
grant execute on function public.get_my_ml_features_payload() to authenticated;

commit;
