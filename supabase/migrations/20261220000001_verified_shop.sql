-- Verified Shop / Shop Mode (claim_shop + optional shop UPI ID).

alter table public.shops
  add column if not exists upi_id text,
  add column if not exists claimed_by uuid references auth.users(id),
  add column if not exists claimed_at timestamptz;

create function public.claim_shop(
  p_shop_id uuid,
  p_upi_id text default null
) returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_shop record;
  v_stats record;
  v_decided int;
  v_upi text;
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;

  select id, claimed_by into v_shop
  from public.shops
  where id = p_shop_id;

  if not found then
    return jsonb_build_object('claimed', false, 'reason', 'SHOP_NOT_FOUND');
  end if;

  if v_shop.claimed_by is not null and v_shop.claimed_by <> v_uid then
    return jsonb_build_object('claimed', false, 'reason', 'ALREADY_CLAIMED');
  end if;

  select distinct_users, green, red, red_users into v_stats
  from public.shop_stats(60)
  where shop_id = p_shop_id;

  v_decided := coalesce(v_stats.green, 0) + coalesce(v_stats.red, 0);
  if not (
    coalesce(v_stats.distinct_users, 0) >= 5
    and coalesce(v_stats.green, 0) >= 5
    and coalesce(v_stats.green, 0) * 10 >= v_decided * 9
    and coalesce(v_stats.red_users, 0) <= 1
    and not (
      coalesce(v_stats.red_users, 0) >= 3
      and v_decided > 0
      and coalesce(v_stats.red, 0) * 10 >= v_decided * 3
    )
  ) then
    return jsonb_build_object('claimed', false, 'reason', 'NOT_PASSING_YET');
  end if;

  v_upi := nullif(trim(coalesce(p_upi_id, '')), '');
  if v_upi is not null and v_upi !~ '^[a-zA-Z0-9._-]+@[a-zA-Z0-9.-]+$' then
    return jsonb_build_object('claimed', false, 'reason', 'INVALID_UPI_ID');
  end if;

  update public.shops
  set claimed_by = v_uid,
      claimed_at = coalesce(claimed_at, now()),
      upi_id = coalesce(v_upi, upi_id)
  where id = p_shop_id;

  return jsonb_build_object(
    'claimed', true,
    'shop_id', p_shop_id,
    'upi_id', v_upi
  );
end;
$$;

revoke all on function public.claim_shop(uuid, text) from public, anon;
grant execute on function public.claim_shop(uuid, text) to authenticated;
