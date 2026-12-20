-- Community "Aaj Ka Bhaav" (hyperlocal price board).
-- Privacy: user GPS is rounded to 2 decimal places (~1.1 km grid) so exact
-- user location is never stored. Writes go through submit_price_report only.

create table public.price_reports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id),
  item text not null check (char_length(trim(item)) between 2 and 40),
  item_key text not null check (char_length(item_key) between 2 and 40),
  rate_per_kg real not null check (rate_per_kg > 0 and rate_per_kg <= 10000),
  area text,
  lat double precision not null,
  lng double precision not null,
  is_test boolean not null default false,
  reported_at timestamptz not null default now()
);

create index price_reports_recent on public.price_reports (reported_at desc, item_key);
create index price_reports_user_day on public.price_reports (user_id, reported_at);

alter table public.price_reports enable row level security;
revoke all on public.price_reports from anon, authenticated;
grant select, delete on public.price_reports to authenticated;

create policy price_reports_read_own on public.price_reports
  for select to authenticated using (user_id = (select auth.uid()));
create policy price_reports_delete_own on public.price_reports
  for delete to authenticated using (user_id = (select auth.uid()));

create function public.submit_price_report(
  p_item text,
  p_rate_per_kg double precision,
  p_lat double precision,
  p_lng double precision,
  p_area text default null,
  p_is_test boolean default false
) returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_clean text;
  v_key text;
  v_area text;
  v_today_count int;
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;

  v_clean := regexp_replace(trim(coalesce(p_item, '')), '\s+', ' ', 'g');
  if char_length(v_clean) < 2 or char_length(v_clean) > 40 then
    return jsonb_build_object('accepted', false, 'reason', 'INVALID_ITEM');
  end if;
  v_key := lower(v_clean);

  if p_rate_per_kg is null or p_rate_per_kg <= 0 or p_rate_per_kg > 10000 then
    return jsonb_build_object('accepted', false, 'reason', 'INVALID_RATE');
  end if;

  if p_lat is null or p_lng is null or p_lat < -90 or p_lat > 90 or p_lng < -180 or p_lng > 180 then
    return jsonb_build_object('accepted', false, 'reason', 'INVALID_LOCATION');
  end if;

  select count(*)::int into v_today_count
  from public.price_reports
  where user_id = v_uid
    and (reported_at at time zone 'Asia/Kolkata')::date
      = (now() at time zone 'Asia/Kolkata')::date;

  if v_today_count >= 30 then
    return jsonb_build_object('accepted', false, 'reason', 'DAILY_LIMIT');
  end if;

  v_area := nullif(trim(coalesce(p_area, '')), '');

  -- Round to 2 decimal places (~1.1 km grid) so exact GPS is never stored.
  insert into public.price_reports (
    user_id, item, item_key, rate_per_kg, area, lat, lng, is_test
  ) values (
    v_uid,
    v_clean,
    v_key,
    p_rate_per_kg,
    v_area,
    round(p_lat::numeric, 2)::double precision,
    round(p_lng::numeric, 2)::double precision,
    coalesce(p_is_test, false)
  ) returning id into v_id;

  return jsonb_build_object(
    'accepted', true,
    'id', v_id,
    'item_key', v_key
  );
end;
$$;

create function public.area_prices(
  p_lat double precision,
  p_lng double precision,
  p_radius_m double precision default 5000,
  p_days int default 3
) returns table (
  item_key text,
  display_name text,
  min_rate real,
  max_rate real,
  median_rate real,
  report_count int,
  latest_at timestamptz
)
language sql security definer stable
set search_path = ''
as $$
  select
    r.item_key,
    initcap(r.item_key) as display_name,
    min(r.rate_per_kg)::real as min_rate,
    max(r.rate_per_kg)::real as max_rate,
    percentile_cont(0.5) within group (order by r.rate_per_kg)::real as median_rate,
    count(*)::int as report_count,
    max(r.reported_at) as latest_at
  from public.price_reports r
  where r.reported_at >= now() - make_interval(days => greatest(1, coalesce(p_days, 3)))
    and public.distance_m(p_lat, p_lng, r.lat, r.lng) <= greatest(500.0, coalesce(p_radius_m, 5000.0))
  group by r.item_key
  order by count(*) desc, max(r.reported_at) desc;
$$;

revoke all on function public.submit_price_report(text, double precision, double precision, double precision, text, boolean) from public, anon;
grant execute on function public.submit_price_report(text, double precision, double precision, double precision, text, boolean) to authenticated;

revoke all on function public.area_prices(double precision, double precision, double precision, int) from public, anon;
grant execute on function public.area_prices(double precision, double precision, double precision, int) to authenticated;
