-- TESTING.md §6.1: shop_stats.
begin;
create extension if not exists pgtap with schema extensions;
select plan(8);

insert into auth.users (id, aud, role)
select ('00000000-0000-0000-0000-00000000000' || n)::uuid,
       'authenticated', 'authenticated'
from generate_series(1, 6) n;

select set_config('test.stats_before',
  (select count(*)::text from public.shops), true);

insert into public.shops (id, name, lat, lng, created_by) values
  ('bbbbbbbb-0000-0000-0000-000000000001', 'Window shop', 21.0, 72.0, '00000000-0000-0000-0000-000000000001'),
  ('bbbbbbbb-0000-0000-0000-000000000002', 'Users shop',  21.1, 72.0, '00000000-0000-0000-0000-000000000001'),
  ('bbbbbbbb-0000-0000-0000-000000000003', 'Red shop',    21.2, 72.0, '00000000-0000-0000-0000-000000000001');

-- Direct inserts as the test owner, to control age and counted.
create function pg_temp.add_check(shop uuid, usr int, st text, conf boolean,
  is_counted boolean, age interval) returns void language sql as $$
  insert into public.map_checks (shop_id, user_id, p_g, a_g, g_g, t_g, step_g,
    confirmed, status, counted, distance_m, accuracy_m, checked_at)
  values (shop, ('00000000-0000-0000-0000-00000000000' || usr)::uuid,
    210, 210, 1000, 1210, 5, conf, st, is_counted, 5, 10, now() - age);
$$;

-- Window: 59 and 61 days old.
select pg_temp.add_check('bbbbbbbb-0000-0000-0000-000000000001', 1, 'GREEN', false, true, interval '59 days');
select pg_temp.add_check('bbbbbbbb-0000-0000-0000-000000000001', 2, 'GREEN', false, true, interval '61 days');

-- 6 counted checks from 5 users, plus one not counted.
select pg_temp.add_check('bbbbbbbb-0000-0000-0000-000000000002', u, 'GREEN', false, true, interval '1 day')
from generate_series(1, 5) u;
select pg_temp.add_check('bbbbbbbb-0000-0000-0000-000000000002', 1, 'GREEN', false, true, interval '2 days');
select pg_temp.add_check('bbbbbbbb-0000-0000-0000-000000000002', 6, 'GREEN', false, false, interval '1 day');

-- 3 confirmed REDs from 2 users.
select pg_temp.add_check('bbbbbbbb-0000-0000-0000-000000000003', 1, 'RED', true, true, interval '1 day');
select pg_temp.add_check('bbbbbbbb-0000-0000-0000-000000000003', 1, 'RED', true, true, interval '3 days');
select pg_temp.add_check('bbbbbbbb-0000-0000-0000-000000000003', 2, 'RED', true, true, interval '1 day');

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000006","role":"authenticated"}', true);

select is(
  (select green from public.shop_stats() where shop_id = 'bbbbbbbb-0000-0000-0000-000000000001'),
  1, 'only the 59-day-old check counts');
select is(
  (select distinct_users from public.shop_stats() where shop_id = 'bbbbbbbb-0000-0000-0000-000000000002'),
  5, '6 counted checks from 5 users: distinctUsers = 5');
select is(
  (select green from public.shop_stats() where shop_id = 'bbbbbbbb-0000-0000-0000-000000000002'),
  6, 'counted = false rows are not included');
select is(
  (select row(red, red_users)::text from public.shop_stats() where shop_id = 'bbbbbbbb-0000-0000-0000-000000000003'),
  row(3, 2)::text, '3 confirmed REDs from 2 users: red = 3, redUsers = 2');
select is(
  (select count(*)::int from public.shop_stats())
    - current_setting('test.stats_before')::int,
  3,
  'every shop is listed, even other users'' checks are summed');
select is(
  (select count(*)::int from public.shop_stats(30)
    where shop_id = 'bbbbbbbb-0000-0000-0000-000000000001' and green > 0),
  0, 'window_days can be changed');

-- No user ids in the output.
select is(
  (select proargnames from pg_proc where proname = 'shop_stats'),
  array['window_days', 'shop_id', 'distinct_users', 'green', 'yellow',
        'red', 'red_users', 'latest_check_at'],
  'shop_stats returns totals only');
select is(
  (select count(*)::int from public.shop_stats() s
    where s::text like '%00000000-0000-0000-0000-0000000000%'),
  0, 'shop_stats output contains no user ids');

select * from finish();
rollback;
