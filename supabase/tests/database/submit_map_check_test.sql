-- TESTING.md §6.1: submit_map_check.
begin;
create extension if not exists pgtap with schema extensions;
select plan(15);

-- Users and shops (as the test owner, before switching role).
insert into auth.users (id, aud, role) values
  ('11111111-1111-1111-1111-111111111111', 'authenticated', 'authenticated'),
  ('22222222-2222-2222-2222-222222222222', 'authenticated', 'authenticated'),
  ('33333333-3333-3333-3333-333333333333', 'authenticated', 'authenticated'),
  ('44444444-4444-4444-4444-444444444444', 'authenticated', 'authenticated');
insert into public.shops (id, name, lat, lng, created_by) values
  ('aaaaaaaa-0000-0000-0000-000000000001', 'Shop one',   21.2380, 72.8890, '11111111-1111-1111-1111-111111111111'),
  ('aaaaaaaa-0000-0000-0000-000000000002', 'Shop two',   21.2500, 72.8890, '11111111-1111-1111-1111-111111111111'),
  ('aaaaaaaa-0000-0000-0000-000000000003', 'Shop three', 21.2600, 72.8890, '11111111-1111-1111-1111-111111111111');

-- User 1 ----------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}', true);

select is(
  public.submit_map_check('aaaaaaaa-0000-0000-0000-000000000001',
    210, 210, 1000, 1210, 5, false, 21.2380, 72.8890, 10),
  '{"accepted": true, "counted": true, "reason": null, "status": "GREEN"}'::jsonb,
  'valid check at the shop: accepted and counted');

select is(
  public.submit_map_check('aaaaaaaa-0000-0000-0000-000000000001',
    210, 210, 1000, 1210, 5, false, 21.2380, 72.8890, 10),
  '{"accepted": true, "counted": false, "reason": "ALREADY_COUNTED_TODAY", "status": "GREEN"}'::jsonb,
  'second check, same shop, same India day: saved but not counted');

select is(
  public.submit_map_check('aaaaaaaa-0000-0000-0000-000000000002',
    210, 230, 1100, 1330, 5, true, 21.2500, 72.8890, 10,
    p_status => 'GREEN') ->> 'status',
  'RED', 'app says GREEN for RED readings: server answers RED');
select is(
  (select status from public.map_checks
    where shop_id = 'aaaaaaaa-0000-0000-0000-000000000002'),
  'RED', 'and saves RED');

select is(
  public.submit_map_check('aaaaaaaa-0000-0000-0000-000000000001',
    210, 210, 1000, 900, 5, false, 21.2380, 72.8890, 10) ->> 'reason',
  'READINGS_INCONSISTENT', 'T less than G is rejected');

select is(
  public.submit_map_check('aaaaaaaa-0000-0000-0000-000000000001',
    210, 210, 1000, 1210, 5, false, 21.2380 + 150 / 111194.92664455873,
    72.8890, 10) ->> 'reason',
  'TOO_FAR_FROM_SHOP', 'user 150 m away is rejected');

select is(
  public.submit_map_check('aaaaaaaa-0000-0000-0000-000000000001',
    210, 210, 1000, 1210, 5, false, 21.2380, 72.8890, 80) ->> 'reason',
  'GPS_NOT_ACCURATE', 'GPS accuracy 80 m is rejected');

select is(
  (select count(*)::int from public.map_checks), 3,
  'rejected checks are not saved');

-- The saved row keeps distance and accuracy, never the user's position.
select columns_are('public', 'map_checks', array[
  'id', 'shop_id', 'user_id', 'p_g', 'a_g', 'g_g', 't_g', 'step_g',
  'confirmed', 'status', 'counted', 'distance_m', 'accuracy_m',
  'checked_at', 'created_at'],
  'map_checks has no column for the user''s own location');
select ok(
  (select bool_and(distance_m < 1 and accuracy_m = 10) from public.map_checks),
  'saved rows have distance_m and accuracy_m');

-- User 2: next India day ------------------------------------------------
select set_config('request.jwt.claims',
  '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}', true);
select is(
  public.submit_map_check('aaaaaaaa-0000-0000-0000-000000000001',
    210, 210, 1000, 1210, 5, false, 21.2380, 72.8890, 10,
    p_checked_at => now() - interval '1 day') ->> 'counted',
  'true', 'check yesterday counted');
select is(
  public.submit_map_check('aaaaaaaa-0000-0000-0000-000000000001',
    210, 210, 1000, 1210, 5, false, 21.2380, 72.8890, 10) ->> 'counted',
  'true', 'same user, same shop, next India day: counted');

-- User 3: daily limit ---------------------------------------------------
select set_config('request.jwt.claims',
  '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}', true);
select is(
  (select count(*)::int from (
     select public.submit_map_check('aaaaaaaa-0000-0000-0000-000000000001',
       210, 210, 1000, 1210, 5, false, 21.2380, 72.8890, 10) as r
     from generate_series(1, 20)) x
   where (r ->> 'accepted')::boolean),
  20, '20 submissions in a day are accepted');
select is(
  public.submit_map_check('aaaaaaaa-0000-0000-0000-000000000001',
    210, 210, 1000, 1210, 5, false, 21.2380, 72.8890, 10) ->> 'reason',
  'DAILY_LIMIT', '21st submission in a day is rejected');

-- User 4: unconfirmed RED counts as yellow ------------------------------
select set_config('request.jwt.claims',
  '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}', true);
select public.submit_map_check('aaaaaaaa-0000-0000-0000-000000000003',
  210, 230, 1100, 1330, 5, false, 21.2600, 72.8890, 10);
select is(
  (select row(yellow, red)::text from public.shop_stats()
    where shop_id = 'aaaaaaaa-0000-0000-0000-000000000003'),
  row(1, 0)::text, 'RED with confirmed = false counts as yellow');

select * from finish();
rollback;
