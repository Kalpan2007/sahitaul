-- TESTING.md §6.1: add_shop (PRD §9.8).
begin;
create extension if not exists pgtap with schema extensions;
select plan(8);

insert into auth.users (id, aud, role) values
  ('dddd0000-0000-0000-0000-00000000000d', 'authenticated', 'authenticated');
insert into public.shops (id, name, lat, lng, created_by) values
  ('eeeeeeee-0000-0000-0000-000000000001', 'ramesh  sabzi.', 21.2380, 72.8890,
   'dddd0000-0000-0000-0000-00000000000d'),
  ('eeeeeeee-0000-0000-0000-000000000002', 'Gupta Kirana', 21.3000, 72.8890,
   'dddd0000-0000-0000-0000-00000000000d');

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"dddd0000-0000-0000-0000-00000000000d","role":"authenticated"}', true);

-- 1 m north in degrees of latitude.
create function pg_temp.north(m double precision) returns double precision
  language sql as $$ select m / 111194.92664455873 $$;

select is(
  public.add_shop('R', 21.0, 72.0, 21.0, 72.0, 10) ->> 'reason',
  'NAME_LENGTH', 'name of 1 character is rejected');

select is(
  public.add_shop('Ramesh Sabzi', 21.2380 + pg_temp.north(20), 72.8890,
                  21.2380 + pg_temp.north(20), 72.8890, 10)
    -> 'duplicates' -> 0 ->> 'id',
  'eeeeeeee-0000-0000-0000-000000000001',
  '"Ramesh Sabzi" 20 m from "ramesh  sabzi." is a possible duplicate');

select is(
  public.add_shop('Totally Different', 21.3000 + pg_temp.north(8), 72.8890,
                  21.3000 + pg_temp.north(8), 72.8890, 10)
    -> 'duplicates' -> 0 ->> 'id',
  'eeeeeeee-0000-0000-0000-000000000002',
  'any shop 8 m away is a possible duplicate');

select is(
  public.add_shop('Another Name', 21.2380 + pg_temp.north(20), 72.8890,
                  21.2380 + pg_temp.north(20), 72.8890, 10) ->> 'created',
  'true', 'a different name 20 m away is a new shop');

select is(
  public.add_shop('Far Pin', 21.5, 72.8890, 21.5 + pg_temp.north(40), 72.8890, 10)
    ->> 'reason',
  'PIN_TOO_FAR', 'pin more than 30 m from the user is rejected');

select is(
  public.add_shop('Indoor Shop', 21.6, 72.8890, 21.6, 72.8890, 80) ->> 'reason',
  'GPS_NOT_ACCURATE', 'poor GPS accuracy is rejected');

select is(
  public.add_shop('Ramesh Sabzi', 21.2380 + pg_temp.north(20), 72.8890,
                  21.2380 + pg_temp.north(20), 72.8890, 10,
                  p_force => true, p_is_test => true) ->> 'created',
  'true', 'after seeing duplicates the user can still add it');
select is(
  (select is_test from public.shops where name = 'Ramesh Sabzi'), true,
  'test shops are marked is_test');

select * from finish();
rollback;
