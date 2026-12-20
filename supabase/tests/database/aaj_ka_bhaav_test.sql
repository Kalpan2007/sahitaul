-- pgTAP tests for Aaj Ka Bhaav (price_reports, submit_price_report, area_prices).
begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

insert into auth.users (id, aud, role) values
  ('aaaa1111-0000-0000-0000-000000000001', 'authenticated', 'authenticated'),
  ('bbbb1111-0000-0000-0000-000000000002', 'authenticated', 'authenticated');

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"aaaa1111-0000-0000-0000-000000000001","role":"authenticated"}', true);

-- 1. Valid report accepted and coordinates rounded to 2 decimal places.
select is(
  (public.submit_price_report('  Tomato  ', 40, 21.2384, 72.8896, 'Market', true)->>'accepted')::boolean,
  true,
  'valid price report is accepted'
);

select is(
  (select row(lat, lng)::text from public.price_reports where user_id = 'aaaa1111-0000-0000-0000-000000000001' limit 1),
  row(21.24::double precision, 72.89::double precision)::text,
  'exact GPS is rounded to ~1.1 km grid'
);

-- 2. Validation rejections.
select is(
  public.submit_price_report('a', 40, 21.238, 72.889)->>'reason',
  'INVALID_ITEM',
  '1-char item is rejected'
);
select is(
  public.submit_price_report('Tomato', 0, 21.238, 72.889)->>'reason',
  'INVALID_RATE',
  'zero rate is rejected'
);
select is(
  public.submit_price_report('Tomato', 20000, 21.238, 72.889)->>'reason',
  'INVALID_RATE',
  'unreasonably high rate is rejected'
);

-- 3. Direct insert is blocked by RLS.
select throws_ok(
  $$ insert into public.price_reports (user_id, item, item_key, rate_per_kg, lat, lng)
     values ('aaaa1111-0000-0000-0000-000000000001', 'Onion', 'onion', 35, 21.24, 72.89) $$,
  '42501', null, 'direct insert into price_reports is blocked'
);

-- 4. User B adds two more tomato prices, then reads aggregated area_prices.
select set_config('request.jwt.claims',
  '{"sub":"bbbb1111-0000-0000-0000-000000000002","role":"authenticated"}', true);
select public.submit_price_report('tomato', 50, 21.239, 72.890, 'Market', true);
select public.submit_price_report('TOMATO', 60, 21.237, 72.888, 'Market', true);

-- User B cannot read User A's individual rows directly.
select is(
  (select count(*)::int from public.price_reports where user_id = 'aaaa1111-0000-0000-0000-000000000001'),
  0,
  'user B cannot read user A''s price_reports'
);

-- Aggregated area_prices combines all 3 reports: min=40, max=60, median=50.
select is(
  (select row(min_rate, max_rate, median_rate, report_count)::text
   from public.area_prices(21.238, 72.889)
   where item_key = 'tomato'),
  row(40::real, 60::real, 50::real, 3)::text,
  'area_prices returns min, max, median and count'
);

-- 5. Far away query (> 5 km) does not include these reports.
select is(
  (select count(*)::int from public.area_prices(22.0, 73.0) where item_key = 'tomato'),
  0,
  'area_prices filters out reports outside radius'
);

-- 6. Signed-out user cannot call area_prices.
reset role;
set local role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', true);
select throws_ok(
  $$ select * from public.area_prices(21.238, 72.889) $$,
  '42501', null, 'signed-out user cannot call area_prices'
);

select * from finish();
rollback;
