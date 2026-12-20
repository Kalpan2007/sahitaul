# Supabase setup — Trust Map

The Trust Map (PRD §9) is the only part of SahiTaul that uses a server. Without
the two `--dart-define` values below the app hides the map and everything else
works offline, exactly as before.

**Rules**
- The app only ever gets the **anon (publishable) key**. Never put the
  `service_role` / secret key in the app, in `--dart-define`, or in git.
- Never commit keys. The local keys are printed by `supabase start`; cloud keys
  live in the Supabase dashboard.
- All writes go through the database functions `submit_map_check` and
  `add_shop`. Row level security blocks everything else (PRD §9.12).

## 1. Start the local database

You need Docker Desktop running and the Supabase CLI
(<https://supabase.com/docs/guides/local-development/cli/getting-started>). On
Kalpan's PC the CLI is at `K:\tools\supabase\supabase.exe`.

```bash
cd sahitaul
supabase start        # first run downloads the Docker images (a few minutes)
```

This starts Postgres, Auth and the API on your PC and applies every file in
`supabase/migrations/`. It prints:

```text
API URL:   http://127.0.0.1:54321
DB URL:    postgresql://postgres:postgres@127.0.0.1:54322/postgres
Studio:    http://127.0.0.1:54323
anon key:  eyJ...           <- the app uses this one
service_role key: eyJ...    <- never in the app
```

Run `supabase status` to see them again. `supabase stop` stops it;
`supabase db reset` wipes the local data and re-applies the migrations.

Anonymous sign-ins are already on for the local stack
(`supabase/config.jsonc`, `auth.enable_anonymous_sign_ins = true`). This CLI
version uses `config.jsonc`; older ones use `config.toml` with the same keys.

## 2. Run the server tests

```bash
supabase test db
```

Runs the pgTAP tests in `supabase/tests/database/` (TESTING.md §6.1): server
status recomputation, the 100 m / 50 m / 20-a-day / once-a-day rules, the
60-day window, access rules and `add_shop`.

`scale_status_generated_test.sql` proves the server's GREEN/YELLOW/RED matches
the app's Dart maths. It is generated; after changing `lib/core/scale_check.dart`
or the SQL `scale_status` function, regenerate it:

```bash
dart run tool/gen_sql_scale_tests.dart
```

## 3. Run the app against the local database

A phone cannot reach your PC's `127.0.0.1`. Two options:

**USB (simplest):** forward the port, then use `127.0.0.1`.

```bash
adb reverse tcp:54321 tcp:54321
flutter run \
  --dart-define=SUPABASE_URL=http://127.0.0.1:54321 \
  --dart-define=SUPABASE_ANON_KEY=<anon key from supabase status>
```

**Same Wi-Fi:** use the PC's LAN address, e.g.
`--dart-define=SUPABASE_URL=http://192.168.1.20:54321`, and allow port 54321 in
the PC firewall.

Debug builds allow plain `http` for this (`android/app/src/debug/AndroidManifest.xml`).
Release builds are https-only, so they need a cloud project.

Tip: keep the defines in `config/local.json` (git-ignored; copy from
`config/dart_defines.example.json`) and pass it with
`--dart-define-from-file=config/local.json`:

```json
{ "SUPABASE_URL": "http://127.0.0.1:54321", "SUPABASE_ANON_KEY": "eyJ..." }
```

## 4. Connect a cloud project

1. Create a project in the Supabase dashboard (region: Mumbai, `ap-south-1`).
2. In **Authentication → Sign In / Providers**, turn on **Anonymous sign-ins**.
3. In **Authentication → Attack Protection**, turn on **CAPTCHA** before any
   public release (PRD §9.7).
4. Link and push the migrations:

   ```bash
   supabase login
   supabase link --project-ref <project-ref>
   supabase db push          # applies supabase/migrations/*.sql
   ```

5. Run the server tests against it once, if you want, with
   `supabase test db --linked`. They run inside a transaction and roll back.
6. Copy `config/dart_defines.example.json` to `config/cloud.json` (git-ignored)
   and fill in the cloud URL and **publishable** (`sb_publishable_...`) or
   legacy `anon` key from **Project Settings → API Keys** (`supabase_flutter`
   2.18.5 accepts both). Share `config/cloud.json` privately with teammates,
   never through GitHub. Then run or build with:

   ```bash
   flutter run --dart-define-from-file=config/cloud.json
   flutter build apk --debug --dart-define-from-file=config/cloud.json
   ```

7. Before a public release, also move map tiles off the public OpenStreetMap
   servers (PRD §9.10).

## 5. What is in the database

| Object | What it does |
|---|---|
| `shops`, `map_checks` | Tables from PRD §9.12. `map_checks` stores distance and GPS accuracy, never the user's position. |
| `submit_map_check(...)` | The only way to add a check. Recomputes the status from raw readings, applies PRD §9.5, returns `{accepted, counted, reason, status}`. |
| `add_shop(...)` | The only way to add a shop. Name 2–60, pin within 30 m of the user, duplicate check (PRD §9.8). |
| `shop_stats(window_days default 60)` | Totals per shop, no user ids. The app turns them into a label (PRD §9.4). |
| RLS | Signed-in users read shops and `shop_stats`; read and delete only their own checks; nobody inserts or updates directly; signed-out users get nothing. |
