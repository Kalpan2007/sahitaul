-- TESTING.md §6.1: access rules (row level security).
begin;
create extension if not exists pgtap with schema extensions;
select plan(11);

insert into auth.users (id, aud, role) values
  ('aaaa0000-0000-0000-0000-00000000000a', 'authenticated', 'authenticated'),
  ('bbbb0000-0000-0000-0000-00000000000b', 'authenticated', 'authenticated');
select set_config('test.shops_before',
  (select count(*)::text from public.shops), true);
insert into public.shops (id, name, lat, lng, created_by) values
  ('cccccccc-0000-0000-0000-000000000001', 'Shop', 21.2380, 72.8890,
   'aaaa0000-0000-0000-0000-00000000000a');

-- User A adds two checks through the function.
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"aaaa0000-0000-0000-0000-00000000000a","role":"authenticated"}', true);
select public.submit_map_check('cccccccc-0000-0000-0000-000000000001',
  210, 210, 1000, 1210, 5, false, 21.2380, 72.8890, 10);
select public.submit_map_check('cccccccc-0000-0000-0000-000000000001',
  210, 210, 1000, 1210, 5, false, 21.2380, 72.8890, 10);
select is((select count(*)::int from public.map_checks), 2,
  'user A sees own rows');

-- User B.
select set_config('request.jwt.claims',
  '{"sub":"bbbb0000-0000-0000-0000-00000000000b","role":"authenticated"}', true);
select is((select count(*)::int from public.map_checks), 0,
  'user B reads nothing of user A''s map_checks');
delete from public.map_checks;
select is((select count(*)::int from public.shop_stats() where green = 1), 1,
  'user B cannot delete user A''s rows (nothing removed)');
select throws_ok(
  $$ insert into public.map_checks (shop_id, user_id, p_g, a_g, g_g, t_g,
       step_g, confirmed, status, counted, distance_m, accuracy_m, checked_at)
     values ('cccccccc-0000-0000-0000-000000000001',
       'bbbb0000-0000-0000-0000-00000000000b', 210, 210, 1000, 1210, 5,
       false, 'GREEN', true, 0, 5, now()) $$,
  '42501', null, 'direct insert into map_checks is not allowed');
select throws_ok(
  $$ update public.map_checks set status = 'RED' $$,
  '42501', null, 'direct update of map_checks is not allowed');
select throws_ok(
  $$ insert into public.shops (name, lat, lng, created_by)
     values ('Sneaky', 1, 1, 'bbbb0000-0000-0000-0000-00000000000b') $$,
  '42501', null, 'direct insert into shops is not allowed');
select is(
  (select count(*)::int from public.shops)
    - current_setting('test.shops_before')::int,
  1,
  'signed-in users can read shops');

-- User A deletes one own row.
select set_config('request.jwt.claims',
  '{"sub":"aaaa0000-0000-0000-0000-00000000000a","role":"authenticated"}', true);
delete from public.map_checks
 where id = (select id from public.map_checks limit 1);
select is((select count(*)::int from public.map_checks), 1,
  'user A can delete own row');

-- Signed out.
reset role;
set local role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', true);
select throws_ok($$ select * from public.shops $$, '42501', null,
  'signed-out request to shops is not allowed');
select throws_ok($$ select * from public.shop_stats() $$, '42501', null,
  'signed-out request to shop_stats is not allowed');
select throws_ok(
  $$ select public.submit_map_check('cccccccc-0000-0000-0000-000000000001',
       210, 210, 1000, 1210, 5, false, 21.2380, 72.8890, 10) $$,
  '42501', null, 'signed-out users cannot submit');

select * from finish();
rollback;
