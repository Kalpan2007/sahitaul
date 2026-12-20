-- pgTAP tests for Verified Shop (claim_shop).
begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

insert into auth.users (id, aud, role)
select ('cccc1111-0000-0000-0000-00000000000' || n)::uuid,
       'authenticated', 'authenticated'
from generate_series(1, 6) n;

insert into public.shops (id, name, lat, lng, created_by) values
  ('dddd1111-0000-0000-0000-000000000001', 'Verified Sabzi', 21.238, 72.889,
   'cccc1111-0000-0000-0000-000000000001'),
  ('dddd1111-0000-0000-0000-000000000002', 'New Sabzi', 21.239, 72.889,
   'cccc1111-0000-0000-0000-000000000001');

-- Give shop 1 five passing checks from 5 distinct users.
insert into public.map_checks (
  shop_id, user_id, p_g, a_g, g_g, t_g, step_g,
  confirmed, status, counted, distance_m, accuracy_m, checked_at
)
select
  'dddd1111-0000-0000-0000-000000000001',
  ('cccc1111-0000-0000-0000-00000000000' || n)::uuid,
  210, 210, 1000, 1210, 5, false, 'GREEN', true, 5, 10, now() - interval '1 hour'
from generate_series(1, 5) n;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"cccc1111-0000-0000-0000-000000000001","role":"authenticated"}', true);

-- 1. Unverified shop cannot be claimed yet.
select is(
  public.claim_shop('dddd1111-0000-0000-0000-000000000002', 'new@upi')->>'reason',
  'NOT_PASSING_YET',
  'unverified shop cannot be claimed'
);

-- 2. Invalid UPI ID is rejected.
select is(
  public.claim_shop('dddd1111-0000-0000-0000-000000000001', 'bad-upi')->>'reason',
  'INVALID_UPI_ID',
  'invalid UPI ID is rejected'
);

-- 3. Valid PASSING shop can be claimed with valid UPI ID.
select is(
  (public.claim_shop('dddd1111-0000-0000-0000-000000000001', 'ramesh@okaxis')->>'claimed')::boolean,
  true,
  'passing shop can be claimed'
);

-- 4. Another user cannot overwrite an already claimed shop.
select set_config('request.jwt.claims',
  '{"sub":"cccc1111-0000-0000-0000-000000000006","role":"authenticated"}', true);
select is(
  public.claim_shop('dddd1111-0000-0000-0000-000000000001', 'other@ybl')->>'reason',
  'ALREADY_CLAIMED',
  'already claimed shop cannot be claimed by another user'
);

-- 5. Missing shop returns SHOP_NOT_FOUND.
select is(
  public.claim_shop('00000000-0000-0000-0000-000000000000', null)->>'reason',
  'SHOP_NOT_FOUND',
  'missing shop returns SHOP_NOT_FOUND'
);

-- 6. Signed-out user cannot claim.
reset role;
set local role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', true);
select throws_ok(
  $$ select public.claim_shop('dddd1111-0000-0000-0000-000000000001', null) $$,
  '42501', null, 'signed-out user cannot claim shop'
);

select * from finish();
rollback;
