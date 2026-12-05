-- AudricTracker Initial Schema (Supabase Postgres)
-- 8 normalized tables + indexes + strict RLS + 3 query-ready SQL Views
-- Zero base64 photos stored in Postgres (photos remain local on device).

-- ---------------------------------------------------------------------------
-- Helper trigger function: auto-update updated_at on row modification
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  if new.updated_at is null or new.updated_at = old.updated_at then
    new.updated_at = timezone('utc', now());
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 1. profiles (1 row per user: biometrics, formula preference, daily targets)
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default 'Audric',
  gender text not null check (gender in ('male', 'female')),
  birth_date date not null,
  height_cm numeric(5, 1) not null check (height_cm between 80 and 250),
  current_weight_kg numeric(5, 2) not null check (current_weight_kg between 20 and 300),
  body_fat_pct numeric(4, 1) check (body_fat_pct is null or (body_fat_pct between 3 and 70)),
  activity_level text not null check (activity_level in ('sedentary', 'light', 'moderate', 'active', 'very_active')),
  exercise_days_per_week smallint not null default 0 check (exercise_days_per_week between 0 and 7),
  bmr_formula text not null default 'mifflin_st_jeor' check (bmr_formula in ('mifflin_st_jeor', 'who_schofield', 'katch_mcardle')),
  goal_type text not null default 'maintain' check (goal_type in ('cut_mild', 'cut_standard', 'maintain', 'bulk_lean', 'bulk_standard')),
  daily_calorie_target integer not null check (daily_calorie_target between 1000 and 8000),
  protein_target_g numeric(6, 1) not null check (protein_target_g >= 0),
  carbs_target_g numeric(6, 1) not null check (carbs_target_g >= 0),
  fat_target_g numeric(6, 1) not null check (fat_target_g >= 0),
  fiber_target_g numeric(5, 1) not null default 30 check (fiber_target_g >= 0),
  sugar_limit_g numeric(5, 1) not null default 50 check (sugar_limit_g >= 0),
  sodium_limit_mg numeric(7, 1) not null default 2000 check (sodium_limit_mg >= 0),
  updated_at timestamptz not null default timezone('utc', now())
);

create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 2. weight_logs (body weight history for trend & calorie correlation)
-- ---------------------------------------------------------------------------
create table if not exists public.weight_logs (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  logged_date date not null,
  weight_kg numeric(5, 2) not null check (weight_kg between 20 and 300),
  body_fat_pct numeric(4, 1) check (body_fat_pct is null or (body_fat_pct between 3 and 70)),
  note text,
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz
);

create index if not exists idx_weight_logs_user_date
  on public.weight_logs (user_id, logged_date desc);

create unique index if not exists uq_weight_logs_user_date_active
  on public.weight_logs (user_id, logged_date)
  where deleted_at is null;

create trigger trg_weight_logs_updated_at
  before update on public.weight_logs
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 3. packaged_products (barcode & Nutrition Facts AI label cache)
-- ---------------------------------------------------------------------------
create table if not exists public.packaged_products (
  user_id uuid not null references auth.users (id) on delete cascade,
  barcode text not null,
  product_name text not null,
  brand text,
  serving_size_g numeric(7, 1) not null default 100 check (serving_size_g > 0),
  calories_per_serving numeric(7, 1) not null default 0,
  protein_g numeric(6, 2) not null default 0,
  carbs_g numeric(6, 2) not null default 0,
  fat_g numeric(6, 2) not null default 0,
  fiber_g numeric(6, 2) not null default 0,
  sugar_g numeric(6, 2) not null default 0,
  sodium_mg numeric(7, 1) not null default 0,
  source text not null default 'open_food_facts' check (source in ('open_food_facts', 'label_ai', 'manual')),
  updated_at timestamptz not null default timezone('utc', now()),
  primary key (user_id, barcode)
);

create trigger trg_packaged_products_updated_at
  before update on public.packaged_products
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 4. meals (meal session headers + denormalized macro totals, zero photos)
-- ---------------------------------------------------------------------------
create table if not exists public.meals (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  eaten_date date not null,
  eaten_at timestamptz not null,
  meal_slot text not null check (meal_slot in ('sarapan', 'makan_siang', 'makan_malam', 'cemilan')),
  title text not null,
  source text not null check (source in ('photo_ai', 'text_ai', 'barcode', 'label_ai', 'favorite', 'manual')),
  ai_confidence text check (ai_confidence is null or ai_confidence in ('high', 'medium', 'low')),
  ai_notes text,
  total_calories numeric(7, 1) not null default 0,
  total_protein_g numeric(6, 2) not null default 0,
  total_carbs_g numeric(6, 2) not null default 0,
  total_fat_g numeric(6, 2) not null default 0,
  total_fiber_g numeric(6, 2) not null default 0,
  total_sugar_g numeric(6, 2) not null default 0,
  total_sodium_mg numeric(7, 1) not null default 0,
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz
);

create index if not exists idx_meals_user_date
  on public.meals (user_id, eaten_date desc, eaten_at desc);

create index if not exists idx_meals_user_updated
  on public.meals (user_id, updated_at);

create trigger trg_meals_updated_at
  before update on public.meals
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 5. meal_items (itemized foods per meal: fast SQL analytics & top foods)
-- ---------------------------------------------------------------------------
create table if not exists public.meal_items (
  id uuid primary key,
  meal_id uuid not null references public.meals (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  eaten_date date not null,
  food_name text not null,
  food_category text,
  portion_label text not null default '1 porsi',
  grams numeric(7, 1) not null default 0 check (grams >= 0),
  portion_multiplier numeric(4, 2) not null default 1.00 check (portion_multiplier > 0),
  barcode text,
  calories numeric(7, 1) not null default 0,
  protein_g numeric(6, 2) not null default 0,
  carbs_g numeric(6, 2) not null default 0,
  fat_g numeric(6, 2) not null default 0,
  fiber_g numeric(6, 2) not null default 0,
  sugar_g numeric(6, 2) not null default 0,
  sodium_mg numeric(7, 1) not null default 0,
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz
);

create index if not exists idx_meal_items_meal
  on public.meal_items (meal_id);

create index if not exists idx_meal_items_user_date
  on public.meal_items (user_id, eaten_date desc);

create index if not exists idx_meal_items_user_food
  on public.meal_items (user_id, lower(food_name));

create trigger trg_meal_items_updated_at
  before update on public.meal_items
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 6. meal_item_micronutrients (1-to-1 split table for vitamins & minerals)
-- ---------------------------------------------------------------------------
create table if not exists public.meal_item_micronutrients (
  meal_item_id uuid primary key references public.meal_items (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  eaten_date date not null,
  vitamin_a_mcg numeric(7, 1) not null default 0,
  vitamin_c_mg numeric(6, 1) not null default 0,
  vitamin_d_mcg numeric(5, 2) not null default 0,
  vitamin_b12_mcg numeric(5, 2) not null default 0,
  calcium_mg numeric(7, 1) not null default 0,
  iron_mg numeric(5, 2) not null default 0,
  potassium_mg numeric(7, 1) not null default 0,
  updated_at timestamptz not null default timezone('utc', now())
);

create index if not exists idx_micros_user_date
  on public.meal_item_micronutrients (user_id, eaten_date desc);

create trigger trg_micros_updated_at
  before update on public.meal_item_micronutrients
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 7. favorite_meals & 8. favorite_meal_items (relational offline templates)
-- ---------------------------------------------------------------------------
create table if not exists public.favorite_meals (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  default_meal_slot text not null default 'sarapan' check (default_meal_slot in ('sarapan', 'makan_siang', 'makan_malam', 'cemilan')),
  total_calories numeric(7, 1) not null default 0,
  total_protein_g numeric(6, 2) not null default 0,
  use_count integer not null default 0,
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz
);

create index if not exists idx_favorite_meals_user
  on public.favorite_meals (user_id, use_count desc);

create trigger trg_favorite_meals_updated_at
  before update on public.favorite_meals
  for each row execute function public.set_updated_at();

create table if not exists public.favorite_meal_items (
  id uuid primary key,
  favorite_meal_id uuid not null references public.favorite_meals (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  food_name text not null,
  food_category text,
  portion_label text not null default '1 porsi',
  grams numeric(7, 1) not null default 0,
  calories numeric(7, 1) not null default 0,
  protein_g numeric(6, 2) not null default 0,
  carbs_g numeric(6, 2) not null default 0,
  fat_g numeric(6, 2) not null default 0,
  fiber_g numeric(6, 2) not null default 0,
  sugar_g numeric(6, 2) not null default 0,
  sodium_mg numeric(7, 1) not null default 0,
  vitamin_a_mcg numeric(7, 1) not null default 0,
  vitamin_c_mg numeric(6, 1) not null default 0,
  vitamin_d_mcg numeric(5, 2) not null default 0,
  vitamin_b12_mcg numeric(5, 2) not null default 0,
  calcium_mg numeric(7, 1) not null default 0,
  iron_mg numeric(5, 2) not null default 0,
  potassium_mg numeric(7, 1) not null default 0,
  updated_at timestamptz not null default timezone('utc', now())
);

create index if not exists idx_favorite_meal_items_fav
  on public.favorite_meal_items (favorite_meal_id);

create trigger trg_favorite_meal_items_updated_at
  before update on public.favorite_meal_items
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Row-Level Security (RLS) on all 8 tables
-- ---------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.weight_logs enable row level security;
alter table public.packaged_products enable row level security;
alter table public.meals enable row level security;
alter table public.meal_items enable row level security;
alter table public.meal_item_micronutrients enable row level security;
alter table public.favorite_meals enable row level security;
alter table public.favorite_meal_items enable row level security;

create policy "profiles_own_all" on public.profiles
  for all using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

create policy "weight_logs_own_all" on public.weight_logs
  for all using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create policy "packaged_products_own_all" on public.packaged_products
  for all using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create policy "meals_own_all" on public.meals
  for all using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create policy "meal_items_own_all" on public.meal_items
  for all using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create policy "micros_own_all" on public.meal_item_micronutrients
  for all using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create policy "favorite_meals_own_all" on public.favorite_meals
  for all using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

create policy "favorite_meal_items_own_all" on public.favorite_meal_items
  for all using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- 3 Ready-to-Query SQL Views (security_invoker = true respects RLS)
-- ---------------------------------------------------------------------------
create or replace view public.v_daily_nutrition
with (security_invoker = true) as
with daily_meals as (
  select
    m.user_id,
    m.eaten_date,
    count(*)::int as meals_count,
    round(sum(m.total_calories)::numeric, 1) as total_calories,
    round(sum(m.total_protein_g)::numeric, 1) as total_protein_g,
    round(sum(m.total_carbs_g)::numeric, 1) as total_carbs_g,
    round(sum(m.total_fat_g)::numeric, 1) as total_fat_g,
    round(sum(m.total_fiber_g)::numeric, 1) as total_fiber_g,
    round(sum(m.total_sugar_g)::numeric, 1) as total_sugar_g,
    round(sum(m.total_sodium_mg)::numeric, 1) as total_sodium_mg
  from public.meals m
  where m.deleted_at is null
  group by m.user_id, m.eaten_date
),
daily_micros as (
  select
    mi.user_id,
    mi.eaten_date,
    round(sum(mic.vitamin_a_mcg)::numeric, 1) as vitamin_a_mcg,
    round(sum(mic.vitamin_c_mg)::numeric, 1) as vitamin_c_mg,
    round(sum(mic.vitamin_d_mcg)::numeric, 2) as vitamin_d_mcg,
    round(sum(mic.vitamin_b12_mcg)::numeric, 2) as vitamin_b12_mcg,
    round(sum(mic.calcium_mg)::numeric, 1) as calcium_mg,
    round(sum(mic.iron_mg)::numeric, 2) as iron_mg,
    round(sum(mic.potassium_mg)::numeric, 1) as potassium_mg
  from public.meal_items mi
  join public.meals m on m.id = mi.meal_id and m.deleted_at is null
  join public.meal_item_micronutrients mic on mic.meal_item_id = mi.id
  where mi.deleted_at is null
  group by mi.user_id, mi.eaten_date
)
select
  dm.user_id,
  dm.eaten_date,
  dm.meals_count,
  dm.total_calories,
  p.daily_calorie_target as calorie_target,
  round((dm.total_calories - coalesce(p.daily_calorie_target, 0))::numeric, 1) as calorie_diff,
  dm.total_protein_g,
  dm.total_carbs_g,
  dm.total_fat_g,
  dm.total_fiber_g,
  dm.total_sugar_g,
  (dm.total_sugar_g > coalesce(p.sugar_limit_g, 50)) as sugar_over_who,
  dm.total_sodium_mg,
  (dm.total_sodium_mg > coalesce(p.sodium_limit_mg, 2000)) as sodium_over_who,
  coalesce(dmic.vitamin_a_mcg, 0) as vitamin_a_mcg,
  coalesce(dmic.vitamin_c_mg, 0) as vitamin_c_mg,
  coalesce(dmic.vitamin_d_mcg, 0) as vitamin_d_mcg,
  coalesce(dmic.vitamin_b12_mcg, 0) as vitamin_b12_mcg,
  coalesce(dmic.calcium_mg, 0) as calcium_mg,
  coalesce(dmic.iron_mg, 0) as iron_mg,
  coalesce(dmic.potassium_mg, 0) as potassium_mg
from daily_meals dm
left join public.profiles p on p.id = dm.user_id
left join daily_micros dmic on dmic.user_id = dm.user_id and dmic.eaten_date = dm.eaten_date;

create or replace view public.v_weekly_nutrition
with (security_invoker = true) as
select
  user_id,
  date_trunc('week', eaten_date)::date as week_start,
  count(*)::int as days_logged,
  round(sum(total_calories)::numeric, 1) as total_calories,
  round(avg(total_calories)::numeric, 1) as avg_daily_calories,
  round(avg(total_protein_g)::numeric, 1) as avg_daily_protein_g,
  round(avg(total_carbs_g)::numeric, 1) as avg_daily_carbs_g,
  round(avg(total_fat_g)::numeric, 1) as avg_daily_fat_g,
  round(avg(total_fiber_g)::numeric, 1) as avg_daily_fiber_g,
  round(avg(total_sugar_g)::numeric, 1) as avg_daily_sugar_g,
  round(avg(total_sodium_mg)::numeric, 1) as avg_daily_sodium_mg
from public.v_daily_nutrition
group by user_id, date_trunc('week', eaten_date)::date;

create or replace view public.v_top_foods
with (security_invoker = true) as
select
  mi.user_id,
  min(mi.food_name) as food_name,
  count(*)::int as times_eaten,
  round(avg(mi.grams)::numeric, 1) as avg_grams,
  round(sum(mi.calories)::numeric, 1) as total_calories,
  round(avg(mi.calories)::numeric, 1) as avg_calories,
  round(sum(mi.protein_g)::numeric, 1) as total_protein_g,
  round(sum(mi.fiber_g)::numeric, 1) as total_fiber_g,
  round(sum(mi.sugar_g)::numeric, 1) as total_sugar_g,
  max(mi.eaten_date) as last_eaten_date
from public.meal_items mi
join public.meals m on m.id = mi.meal_id and m.deleted_at is null
where mi.deleted_at is null
group by mi.user_id, lower(trim(mi.food_name));

-- ---------------------------------------------------------------------------
-- Explicit role grants for authenticated users (required by Supabase Data API)
-- ---------------------------------------------------------------------------
grant usage on schema public to authenticated;

grant select, insert, update, delete on
  public.profiles,
  public.weight_logs,
  public.packaged_products,
  public.meals,
  public.meal_items,
  public.meal_item_micronutrients,
  public.favorite_meals,
  public.favorite_meal_items
to authenticated;

grant select on
  public.v_daily_nutrition,
  public.v_weekly_nutrition,
  public.v_top_foods
to authenticated;
