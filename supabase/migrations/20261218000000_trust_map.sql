-- Trust Map (PRD §9). Tables, access rules and the only write paths:
-- submit_map_check and add_shop. The server never trusts the app's status:
-- it recomputes it from the raw readings (PRD §9.6), and it never stores
-- the user's own location, only the distance to the shop and the accuracy.

-- ---------------------------------------------------------------------------
-- Tables (PRD §9.12)
-- ---------------------------------------------------------------------------

create table public.shops (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 60),
  area text,
  lat double precision not null,
  lng double precision not null,
  is_test boolean not null default false,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

create table public.map_checks (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops(id) on delete cascade,
  user_id uuid not null references auth.users(id),
  p_g real not null, a_g real not null, g_g real not null, t_g real not null,
  step_g int not null,
  confirmed boolean not null,
  status text not null check (status in ('GREEN','YELLOW','RED')),
  counted boolean not null,
  distance_m real not null,
  accuracy_m real not null,
  checked_at timestamptz not null,
  created_at timestamptz not null default now()
);

create index map_checks_shop_checked on public.map_checks (shop_id, checked_at);
create index map_checks_user_created on public.map_checks (user_id, created_at);

-- ---------------------------------------------------------------------------
-- Access rules (row level security)
-- ---------------------------------------------------------------------------

alter table public.shops enable row level security;
alter table public.map_checks enable row level security;

revoke all on public.shops from anon, authenticated;
revoke all on public.map_checks from anon, authenticated;

-- Anyone signed in (anonymous accounts included) can read shops.
grant select on public.shops to authenticated;
create policy shops_read on public.shops
  for select to authenticated using (true);

-- Users read and delete only their own checks. No insert or update grant:
-- writes go through submit_map_check only.
grant select, delete on public.map_checks to authenticated;
create policy map_checks_read_own on public.map_checks
  for select to authenticated using (user_id = (select auth.uid()));
create policy map_checks_delete_own on public.map_checks
  for delete to authenticated using (user_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- Pure helpers
-- ---------------------------------------------------------------------------

-- Great-circle (haversine) distance in metres.
create function public.distance_m(
  lat1 double precision, lng1 double precision,
  lat2 double precision, lng2 double precision
) returns double precision
language sql immutable strict
set search_path = ''
as $$
  select 2 * 6371000.0 * asin(least(1.0, sqrt(
    power(sin(radians(lat2 - lat1) / 2), 2)
    + cos(radians(lat1)) * cos(radians(lat2))
      * power(sin(radians(lng2 - lng1) / 2), 2)
  )));
$$;

-- Scale check status, same rules as lib/core/scale_check.dart (PRD §4).
-- Returns (status, error): exactly one of them is null.
create function public.scale_status(
  p double precision, a double precision, g double precision,
  t double precision, d double precision,
  out status text, out error text
)
language plpgsql immutable
set search_path = ''
as $$
declare
  eps constant double precision := 1e-6;
  added double precision;
  gain_diff double precision;
  offset_diff double precision;
begin
  if p is null or p < 100 or p > 400 then
    error := 'PHONE_WEIGHT_OUT_OF_RANGE'; return;
  end if;
  if a is null or g is null or t is null or a <= 0 or g <= 0 or t <= 0 then
    error := 'READING_NOT_POSITIVE'; return;
  end if;
  added := t - g;
  if added < 0.5 * p or added > 1.5 * p then
    error := 'READINGS_INCONSISTENT'; return;
  end if;
  gain_diff := abs(added - p);
  offset_diff := abs(a - added);
  if gain_diff > 2 * d + eps or offset_diff > 3 * d + eps then
    status := 'RED';
  elsif gain_diff > d + eps or offset_diff > 1.5 * d + eps then
    status := 'YELLOW';
  else
    status := 'GREEN';
  end if;
end;
$$;

-- The calendar day in India.
create function public.india_day(ts timestamptz) returns date
language sql immutable strict
set search_path = ''
as $$ select (ts at time zone 'Asia/Kolkata')::date; $$;

-- Same letters after lowercasing and removing spaces and punctuation.
create function public.normalize_shop_name(n text) returns text
language sql immutable strict
set search_path = ''
as $$ select regexp_replace(lower(n), '[^a-z0-9ऀ-ॿ]', '', 'g'); $$;

-- ---------------------------------------------------------------------------
-- submit_map_check (PRD §9.5, §9.6)
-- ---------------------------------------------------------------------------

create function public.submit_map_check(
  p_shop_id uuid,
  p_phone_g double precision,
  p_a_g double precision,
  p_g_g double precision,
  p_t_g double precision,
  p_step_g int,
  p_confirmed boolean,
  p_lat double precision,
  p_lng double precision,
  p_accuracy_m double precision,
  p_checked_at timestamptz default null,
  p_status text default null -- ignored: the server recomputes it
) returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  shop public.shops%rowtype;
  s record;
  dist double precision;
  at_time timestamptz;
  today_count int;
  is_counted boolean;
begin
  if uid is null then
    return jsonb_build_object('accepted', false, 'counted', false,
      'reason', 'NOT_SIGNED_IN', 'status', null);
  end if;

  select * into shop from public.shops where id = p_shop_id;
  if not found then
    return jsonb_build_object('accepted', false, 'counted', false,
      'reason', 'SHOP_NOT_FOUND', 'status', null);
  end if;

  if p_step_g is null or p_step_g not in (1, 2, 5, 10, 20) then
    return jsonb_build_object('accepted', false, 'counted', false,
      'reason', 'STEP_NOT_ALLOWED', 'status', null);
  end if;

  s := public.scale_status(p_phone_g, p_a_g, p_g_g, p_t_g, p_step_g);
  if s.error is not null then
    return jsonb_build_object('accepted', false, 'counted', false,
      'reason', s.error, 'status', null);
  end if;

  if p_accuracy_m is null or p_accuracy_m > 50 then
    return jsonb_build_object('accepted', false, 'counted', false,
      'reason', 'GPS_NOT_ACCURATE', 'status', s.status);
  end if;

  dist := public.distance_m(p_lat, p_lng, shop.lat, shop.lng);
  if dist is null or dist > 100 then
    return jsonb_build_object('accepted', false, 'counted', false,
      'reason', 'TOO_FAR_FROM_SHOP', 'status', s.status);
  end if;

  -- One user's submissions are handled one at a time.
  perform pg_advisory_xact_lock(hashtextextended(uid::text, 0));

  select count(*) into today_count from public.map_checks
   where user_id = uid
     and public.india_day(created_at) = public.india_day(now());
  if today_count >= 20 then
    return jsonb_build_object('accepted', false, 'counted', false,
      'reason', 'DAILY_LIMIT', 'status', s.status);
  end if;

  -- Offline checks keep their original time, but never a future one.
  at_time := least(coalesce(p_checked_at, now()), now());

  is_counted := not exists (
    select 1 from public.map_checks
     where user_id = uid and shop_id = p_shop_id and counted
       and public.india_day(checked_at) = public.india_day(at_time)
  );

  insert into public.map_checks (
    shop_id, user_id, p_g, a_g, g_g, t_g, step_g, confirmed, status,
    counted, distance_m, accuracy_m, checked_at
  ) values (
    p_shop_id, uid, p_phone_g, p_a_g, p_g_g, p_t_g, p_step_g,
    coalesce(p_confirmed, false), s.status, is_counted, dist, p_accuracy_m,
    at_time
  );

  return jsonb_build_object(
    'accepted', true,
    'counted', is_counted,
    'reason', case when is_counted then null else 'ALREADY_COUNTED_TODAY' end,
    'status', s.status
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- shop_stats (PRD §9.3). Totals only: no user ids leave this function.
-- ---------------------------------------------------------------------------

create function public.shop_stats(window_days int default 60)
returns table (
  shop_id uuid,
  distinct_users int,
  green int,
  yellow int,
  red int,
  red_users int,
  latest_check_at timestamptz
)
language sql stable security definer
set search_path = ''
as $$
  select
    sh.id,
    count(distinct c.user_id)::int,
    (count(*) filter (where c.status = 'GREEN'))::int,
    (count(*) filter (where c.status = 'YELLOW'
                        or (c.status = 'RED' and not c.confirmed)))::int,
    (count(*) filter (where c.status = 'RED' and c.confirmed))::int,
    (count(distinct c.user_id)
       filter (where c.status = 'RED' and c.confirmed))::int,
    max(c.checked_at)
  from public.shops sh
  left join public.map_checks c
    on c.shop_id = sh.id
   and c.counted
   and c.checked_at >= now() - make_interval(days => window_days)
  group by sh.id;
$$;

-- ---------------------------------------------------------------------------
-- add_shop (PRD §9.8)
-- ---------------------------------------------------------------------------

create function public.add_shop(
  p_name text,
  p_lat double precision,
  p_lng double precision,
  p_user_lat double precision,
  p_user_lng double precision,
  p_accuracy_m double precision,
  p_area text default null,
  p_is_test boolean default false,
  p_force boolean default false -- user saw the duplicates and chose "new shop"
) returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  clean_name text := btrim(coalesce(p_name, ''));
  dupes jsonb;
  new_id uuid;
begin
  if uid is null then
    return jsonb_build_object('created', false, 'reason', 'NOT_SIGNED_IN');
  end if;
  if char_length(clean_name) not between 2 and 60 then
    return jsonb_build_object('created', false, 'reason', 'NAME_LENGTH');
  end if;
  if p_accuracy_m is null or p_accuracy_m > 50 then
    return jsonb_build_object('created', false, 'reason', 'GPS_NOT_ACCURATE');
  end if;
  -- The pin may be dragged at most 30 m from where the user stands.
  if public.distance_m(p_lat, p_lng, p_user_lat, p_user_lng) > 30 then
    return jsonb_build_object('created', false, 'reason', 'PIN_TOO_FAR');
  end if;

  if not coalesce(p_force, false) then
    select coalesce(jsonb_agg(jsonb_build_object(
             'id', d.id, 'name', d.name, 'area', d.area,
             'distance_m', round(d.dist::numeric, 1))
             order by d.dist), '[]'::jsonb)
      into dupes
      from (
        select sh.id, sh.name, sh.area,
               public.distance_m(p_lat, p_lng, sh.lat, sh.lng) as dist
          from public.shops sh
      ) d
     where d.dist <= 10
        or (d.dist <= 30
            and public.normalize_shop_name(d.name)
                = public.normalize_shop_name(clean_name));
    if jsonb_array_length(dupes) > 0 then
      return jsonb_build_object('created', false, 'reason', 'POSSIBLE_DUPLICATE',
        'duplicates', dupes);
    end if;
  end if;

  insert into public.shops (name, area, lat, lng, is_test, created_by)
  values (clean_name, nullif(btrim(coalesce(p_area, '')), ''), p_lat, p_lng,
          coalesce(p_is_test, false), uid)
  returning id into new_id;

  return jsonb_build_object('created', true, 'shop_id', new_id);
end;
$$;

-- ---------------------------------------------------------------------------
-- Who may call what
-- ---------------------------------------------------------------------------

revoke all on function public.submit_map_check(uuid, double precision,
  double precision, double precision, double precision, int, boolean,
  double precision, double precision, double precision, timestamptz, text)
  from public, anon;
grant execute on function public.submit_map_check(uuid, double precision,
  double precision, double precision, double precision, int, boolean,
  double precision, double precision, double precision, timestamptz, text)
  to authenticated;

revoke all on function public.shop_stats(int) from public, anon;
grant execute on function public.shop_stats(int) to authenticated;

revoke all on function public.add_shop(text, double precision,
  double precision, double precision, double precision, double precision,
  text, boolean, boolean) from public, anon;
grant execute on function public.add_shop(text, double precision,
  double precision, double precision, double precision, double precision,
  text, boolean, boolean) to authenticated;
