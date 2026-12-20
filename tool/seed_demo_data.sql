-- Demo seed script for prototype video (PRD §9.8: all demo shops are
-- marked is_test = true and show the "Test" tag).
--
-- Usage:
--   1. Replace v_center_lat / v_center_lng below with your city/area coordinates.
--   2. Run in Supabase SQL Editor (or psql against local/cloud DB).
--   3. To remove all demo data later:
--        delete from public.shops where is_test = true;
--        delete from public.price_reports where is_test = true;

do $$
declare
  -- Default: Surat (Adajan/Piplod). Change to your current GPS lat/lng!
  v_center_lat double precision := 21.2380;
  v_center_lng double precision := 72.8890;
  v_shop_count int := 240;

  v_names text[] := array[
    'Ramesh Sabzi Bhandar', 'Ganesh Kirana Store', 'Mahalaxmi Fruit Mart',
    'Kisan Fresh Vegetables', 'Shreeji Dairy & Paneer', 'Patel Provision Store',
    'Ambika Atta Chakki', 'Krishna Sweets & Farsan', 'Sardar Veg Corner',
    'Balaji Dry Fruits', 'Narmada Grain Depot', 'Annapurna Masala',
    'Jalaram Super Mart', 'Kaveri Fruit House', 'Om Sai Sabzi Mandi'
  ];
  v_areas text[] := array[
    'Main Market', 'Station Road', 'Subhash Chowk', 'Gandhi Bazaar',
    'Sector 4', 'Mandir Gali', 'Ring Road', 'Bus Stand'
  ];
  v_items text[] := array[
    'Tomato', 'Aloo', 'Onion', 'Bhindi', 'Paneer', 'Apple', 'Banana', 'Cauliflower'
  ];
  v_base_rates real[] := array[40, 30, 35, 60, 360, 140, 50, 45];

  v_users uuid[] := array[]::uuid[];
  v_uid uuid;
  v_shop_id uuid;
  i int;
  u int;
  v_lat double precision;
  v_lng double precision;
  v_kind int;
  v_status text;
  v_t_g real;
  v_confirmed boolean;
  v_checks int;
begin
  -- Create 12 synthetic demo user IDs in auth.users if not already present.
  for u in 1..12 loop
    v_uid := ('eeeeeeee-0000-0000-0000-0000000000' || lpad(u::text, 2, '0'))::uuid;
    insert into auth.users (id, aud, role)
    values (v_uid, 'authenticated', 'authenticated')
    on conflict (id) do nothing;
    v_users := array_append(v_users, v_uid);
  end loop;

  -- Insert 240 test shops around (v_center_lat, v_center_lng) within ~2.5 km.
  for i in 1..v_shop_count loop
    v_shop_id := gen_random_uuid();
    -- ~0.022 deg is ~2.4 km; first 12 shops stay within ~350 m for immediate visibility.
    if i <= 12 then
      v_lat := v_center_lat + ((random() - 0.5) * 0.005);
      v_lng := v_center_lng + ((random() - 0.5) * 0.005);
    else
      v_lat := v_center_lat + ((random() - 0.5) * 0.040);
      v_lng := v_center_lng + ((random() - 0.5) * 0.040);
    end if;

    v_kind := (i % 10); -- 0..4 PASSING, 5..6 MIXED, 7 DIFFERENCES, 8..9 NOT_ENOUGH

    insert into public.shops (
      id, name, area, lat, lng, is_test, created_by,
      upi_id, claimed_by, claimed_at
    ) values (
      v_shop_id,
      v_names[1 + (i % array_length(v_names, 1))] || ' #' || i,
      v_areas[1 + (i % array_length(v_areas, 1))],
      v_lat,
      v_lng,
      true,
      v_users[1],
      case when v_kind <= 2 then 'shop' || i || '@okaxis' else null end,
      case when v_kind <= 2 then v_users[1] else null end,
      case when v_kind <= 2 then now() - interval '2 days' else null end
    );

    if v_kind <= 4 then
      -- PASSING: 5..7 distinct users, all GREEN
      v_checks := 5 + (i % 3);
      for u in 1..v_checks loop
        insert into public.map_checks (
          shop_id, user_id, p_g, a_g, g_g, t_g, step_g,
          confirmed, status, counted, distance_m, accuracy_m, checked_at
        ) values (
          v_shop_id, v_users[u], 210, 210, 1000, 1210, 5,
          false, 'GREEN', true, 12, 8, now() - (u || ' days')::interval
        );
      end loop;
    elsif v_kind <= 6 then
      -- MIXED: 5 users, mix of GREEN and YELLOW
      for u in 1..5 loop
        v_status := case when u <= 3 then 'GREEN' else 'YELLOW' end;
        v_t_g := case when v_status = 'GREEN' then 1210 else 1220 end;
        insert into public.map_checks (
          shop_id, user_id, p_g, a_g, g_g, t_g, step_g,
          confirmed, status, counted, distance_m, accuracy_m, checked_at
        ) values (
          v_shop_id, v_users[u], 210, 210, 1000, v_t_g, 5,
          false, v_status, true, 15, 10, now() - (u || ' days')::interval
        );
      end loop;
    elsif v_kind = 7 then
      -- DIFFERENCES: 5 users, 3 confirmed RED + 2 GREEN
      for u in 1..5 loop
        v_confirmed := (u <= 3);
        v_status := case when u <= 3 then 'RED' else 'GREEN' end;
        v_t_g := case when u <= 3 then 1230 else 1210 end;
        insert into public.map_checks (
          shop_id, user_id, p_g, a_g, g_g, t_g, step_g,
          confirmed, status, counted, distance_m, accuracy_m, checked_at
        ) values (
          v_shop_id, v_users[u], 210, 210, 1000, v_t_g, 5,
          v_confirmed, v_status, true, 10, 10, now() - (u || ' days')::interval
        );
      end loop;
    else
      -- NOT_ENOUGH: 2 users
      for u in 1..2 loop
        insert into public.map_checks (
          shop_id, user_id, p_g, a_g, g_g, t_g, step_g,
          confirmed, status, counted, distance_m, accuracy_m, checked_at
        ) values (
          v_shop_id, v_users[u], 210, 210, 1000, 1210, 5,
          false, 'GREEN', true, 10, 10, now() - (u || ' hours')::interval
        );
      end loop;
    end if;
  end loop;

  -- Seed Aaj Ka Bhaav price reports around the same area.
  for i in 1..array_length(v_items, 1) loop
    for u in 1..4 loop
      insert into public.price_reports (
        user_id, item, item_key, rate_per_kg, area, lat, lng, is_test, reported_at
      ) values (
        v_users[u],
        v_items[i],
        lower(v_items[i]),
        round((v_base_rates[i] * (0.9 + random() * 0.25))::numeric, 0)::real,
        v_areas[1 + (u % array_length(v_areas, 1))],
        round(v_center_lat::numeric, 2)::double precision,
        round(v_center_lng::numeric, 2)::double precision,
        true,
        now() - (u || ' hours')::interval
      );
    end loop;
  end loop;
end $$;
