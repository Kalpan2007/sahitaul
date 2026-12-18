# PRD — SahiTaul

**Your phone checks the shop's weighing scale and your bill.**

| | |
|---|---|
| **Team** | Team Garuda |
| **Platform** | Android, Flutter (Dart) |
| **Event** | iQOO Builders Cup – India Edition, prototype round |
| **Companion files** | `TESTING.md`, `test/fixtures/*.json`, `tool/reference_scale_check.py`, `tool/reference_trust_map.py` |

This document is written for the people and the coding agent building SahiTaul. Every rule here has a test in `TESTING.md`. If code and this document disagree, this document wins, unless the team changes it.

---

## 1. Product summary

SahiTaul helps daily shoppers in India check two things at small counter scales used for vegetables, fruit, grains, sweets and meat:

1. **Bill check (every day):** the camera reads the scale's weight, the user says the item and rate, and the app shows the correct amount.
2. **Scale check (when in doubt):** the user's own phone, weighed once with its case, becomes a test weight. Three readings show whether the scale adds a percentage, adds a fixed amount, or is fine.

**AI reads the numbers and the voice. Plain maths makes the decision.**

### 1.1 Users

| User | Need |
|---|---|
| Daily shopper (primary) | Know the bill is right, and test the scale when in doubt |
| Honest shopkeeper | Show customers the scale is correct |

### 1.2 Out of scope for the prototype

- Big scrap, grain and farm scales (their steps are too large for a phone test)
- Items sold by count or dozen
- Login with name, phone or email (the Trust Map uses anonymous accounts only)
- Shop accounts, shop claiming, notifications to shops (planned as Shop Mode)
- Area price board (Aaj Ka Bhaav), payments, rewards
- Cloud sync of personal bills and history
- iOS

---

## 2. Priorities

Build in this order. Do not start a lower priority until the higher one passes its tests.

| Priority | Feature | Why |
|---|---|---|
| **P0** | Scale check maths, bill maths, rate parser, keypad entry, all screens, local history | The app must work end to end with typed numbers |
| **P1** | Voice input for rate and readings | Hands-free use at the shop |
| **P1** | Camera digit reader (on-device) | The main AI feature |
| **P2** | Trust Map: shared map of customer scale checks | Turns single checks into community data, which is the business model |
| **P3** | Live Watch: start-at-zero and stable-reading checks | Gives the camera a job typing cannot do |
| **P4** | Live Watch: reading changed after it settled | Nice to have |

---

## 3. Architecture rules

```text
lib/
├── core/        Pure Dart only. No Flutter imports. All maths and parsing.
│   ├── scale_check.dart
│   ├── bill.dart
│   ├── rate_parser.dart
│   ├── hindi_numbers.dart
│   ├── live_watch.dart
│   └── trust_map_rules.dart   (trust label, eligibility, distance)
├── vision/      Camera frames → digit reading (pure-Dart seven-segment decoder)
├── voice/       speech_to_text wrapper → plain text
├── data/        SQLite (sqflite) storage
├── map/         Trust Map: Supabase client, map screen, offline queue
├── ui/          Screens and widgets
└── main.dart
test/            Unit and widget tests
test/fixtures/   Golden JSON files and labelled images
integration_test/
tool/            Reference scripts and model training script
supabase/
├── migrations/  Database tables, functions and access rules
└── tests/database/  pgTAP tests, run with `supabase test db`
```

**Rules**

1. `lib/core/` has no Flutter, camera, voice or database code, so it can be tested in milliseconds.
2. Every AI result (digit reading, voice text) is shown to the user and can be corrected before the maths uses it.
3. Use only these packages unless the team agrees to add one: `camera`, `flutter_litert`, `speech_to_text`, `sqflite`, `path`, plus Flutter's own `integration_test` and `flutter_test`. For the Trust Map only: `supabase_flutter`, `flutter_map`, `geolocator`, and `latlong2` (the position type `flutter_map` uses; agreed by the team).
4. Use Flutter's built-in `ChangeNotifier` or `ValueNotifier` for state. No extra state library.
5. Do not use `tflite_flutter`. It is discontinued; use `flutter_litert`.
6. Android `minSdk` is 24 (required by `flutter_litert`).
7. Only the Trust Map uses the network. Bill check, scale check and history must work fully offline. Android's speech service may use the network by itself; the keypad must always work without it.
8. The server never trusts the app's result. It recomputes everything from the raw readings (section 9.6).

---

## 4. Scale check

### 4.1 Inputs

| Name | Meaning | Unit | Valid range |
|---|---|---|---|
| `P` | Real weight of the phone with its current case | g | 100 to 400 |
| `d` | Scale display step | g | one of 1, 2, 5, 10, 20 (default 5) |
| `A` | Reading with phone alone | g | > 0 |
| `G` | Reading with goods alone | g | > 0 |
| `T` | Reading with goods and phone together | g | > 0 |
| `ratePerKg` | Price for 1,000 g (optional) | ₹ | > 0 |

### 4.2 Validation, in this order

| Check | Error code |
|---|---|
| `P` outside 100 to 400 | `PHONE_WEIGHT_OUT_OF_RANGE` |
| Any of `A`, `G`, `T` is 0 or less | `READING_NOT_POSITIVE` |
| `T - G` is less than `0.5 × P` or more than `1.5 × P` | `READINGS_INCONSISTENT` |

`READINGS_INCONSISTENT` means the readings are mixed up (for example, the phone was not on the scale). Message: *"These readings don't fit together. Please try again."*

### 4.3 Model

A wrong scale is modelled as `reading = k × real + b`.

```text
added = T - G
k     = added / P          scale factor, 1.00 on a correct scale
b     = A - added          fixed error in grams, 0 on a correct scale
```

### 4.4 Decision rule

Compare in grams, not with ratios. This avoids rounding mistakes exactly at the limits.

```text
gainDiff   = |added - P|        rounding alone can make this up to d
offsetDiff = |b|                rounding alone can make this up to 1.5 × d
eps        = 0.000001

RED     if gainDiff > 2d + eps   OR offsetDiff > 3d + eps
YELLOW  else if gainDiff > d + eps OR offsetDiff > 1.5d + eps
GREEN   otherwise
```

### 4.5 Estimated real weight and overcharge

| Status | Estimated real weight `W` | Overcharge |
|---|---|---|
| GREEN | `G` | ₹0 |
| YELLOW | not shown (`null`) | not shown (`null`) |
| RED, and `gainDiff ≤ d + eps` | `max(0, G - b)` | `(G - W) / 1000 × ratePerKg` |
| RED, otherwise | `max(0, (G - b) / k)` | `(G - W) / 1000 × ratePerKg` |

- Round `W` to 0.1 g and overcharge to 2 decimal places.
- Overcharge is `null` when no rate was given.
- A negative overcharge means the scale shows **less**, so the customer got extra. Message: *"This scale shows less than the real weight."*
- Always label `W` as **"about"**. It assumes the error is the same at every weight, which may not be true for every rigged scale.

### 4.6 Large step warning

If `d ≥ 20` or `d / P > 0.08`, show: *"This scale's step is too large for a reliable phone test."* Still show the result.

### 4.7 Second test

- If the first result is RED, ask: *"Unusual reading. Please repeat the test once to confirm."*
- Second result RED → final RED.
- Second result GREEN or YELLOW → final YELLOW, with *"The two tests did not agree."*
- The user may skip the second test. Then show RED marked **"not confirmed"**.

### 4.8 Plain-language explanation

Generate from the numbers, for example:

- Gain: *"Your 210 g phone added 230 g, which is 9.5% extra."*
- Offset: *"With only your phone on it, the scale showed 310 g instead of 210 g."*
- Green: *"Your phone added exactly its own weight. This scale looks right."*

Percentage shown = `(k - 1) × 100`, rounded to 1 decimal place.

### 4.9 Expected results

`test/fixtures/golden_scale_cases.json` holds the exact expected output for 13 cases, made by `tool/reference_scale_check.py`. Dart must match it.

---

## 5. Bill check

### 5.1 Formula

```text
totalRupees = weightGrams / 1000 × ratePerKg      rounded to 2 decimal places
```

| Check | Error code |
|---|---|
| `weightGrams ≤ 0` | `WEIGHT_NOT_POSITIVE` |
| `weightGrams > 50,000` | `WEIGHT_OUT_OF_RANGE` |
| `ratePerKg ≤ 0` | `RATE_NOT_POSITIVE` |

Show the amount as `₹44.00`, and below it the line used: `1.100 kg × ₹40/kg`.

### 5.2 Rate parser

Input is the text from voice or the keypad. Output is `{item, ratePerKg, unitAssumed}` or an error.

**Unit words**

| Words (any case) | Grams |
|---|---|
| kilo, kg, kilogram, किलो | 1,000 |
| aadha kilo, adha kilo, आधा किलो, 500 gram, 500 g | 500 |
| pav, paav, pao, पाव, 250 gram, 250 g | 250 |
| 100 gram, 100 g | 100 |
| any `<number> gram` or `<number> g` | that number |

**Rules**

1. `ratePerKg = price × 1000 / unitGrams`.
2. The price is the number next to *rupees, rupaye, rupaya, rs, ₹, रुपये, रुपया*. If no such word, use the last number that is not part of a unit.
3. No unit word → assume 1 kg and set `unitAssumed: true`. The UI shows *"Per kg?"* so the user can change it.
4. Item = the words before the first number or unit word, trimmed and lowercased for Latin script. No such words → `item: null`.
5. Accept numbers as digits, Hindi words in Latin script (`tees` = 30) and Devanagari words (`तीस` = 30).
6. Number words must cover 1 to 100, plus `sau` / `सौ` (×100) with `dedh` (1.5), `dhai` (2.5) and plain multipliers (`do sau` = 200).
7. Empty text → `EMPTY_INPUT`. No price found → `NO_PRICE_FOUND`.

Expected results: `test/fixtures/rate_parser_cases.json`.

### 5.3 Phone weight setup

- Keypad only, 100 to 400 g, whole grams.
- The user weighs the phone **with its case** on a scale they trust, such as a home kitchen scale.
- Optional note, such as *"Blue cover"*.
- Show *"Weigh again if you change your phone cover."*

---

## 6. Camera digit reader (P1)

### 6.1 Goal

Turn live camera frames of a seven-segment scale display into a number, on the phone, without internet.

### 6.2 Pipeline

```text
Camera frame (YUV) → crop the guide box from the Y (grey) plane, upright
→ background isolate, plain Dart:
    contrast stretch → adaptive threshold (LED and LCD)
    → paint out the display frame → find the row of digits
    → find the decimal point → split into digit boxes (several slants tried)
    → seven-segment decoder: which segments have ink → digit + confidence
→ join digits and decimal point → number
→ vote across recent frames → stable reading
```

Code: `lib/vision/frame_crop.dart` (crop, rotation, stride), `lib/vision/reader/` (reader), `lib/vision/isolate_reader.dart` (background isolate), `lib/vision/reading_session.dart` (voting and time limits).

1. **Guide box:** a fixed rectangle on screen. The user lines the display up inside it. Process only that crop, mapped through the preview's cover fit.
2. **Frame rate:** process at most 5 frames per second, gated with `FrameThrottle` from `flutter_litert` so slow frames are dropped, never queued. Cropping and reading run in one long-lived background isolate so the screen never freezes.
3. **Voting:** keep the last 7 readings. A value is **stable** when at least 5 of the 7 agree. The user then confirms or edits it.
4. **Units:** support kg displays with 3 decimals (`1.100`) and gram displays without decimals (`1100`). The display's format gives the unit: 3 decimals is kg, no decimal point is grams; any other format (`52.8`, `1.10`) gives no value. A leading zero without a point right after it (`0520`) means the point was missed: no value. Convert to grams inside the app. Limit: a gram display with 3 decimals (a lab or jewellery balance, `0.520 g`) is read as kg; these are out of scope.
5. **Confidence:** each digit gets a score from how clearly its segments are on or off, and the two "holes" of an 8 must be empty. If the lowest digit score is under 0.8, the frame gives no value. A frame also gives no value when a digit may be missing, digits touch the frame or the edge of the picture, there is unclear ink next to the number, or the decimal point does not fit the unit. If no value is stable within 3 seconds of digits first appearing (8 seconds if no digits are seen at all), show *"Can't read clearly. Type the number."* and open the keypad.
6. **Torch:** toggle button, off by default.
7. **Debug builds only:** an overlay shows the crop, the processed image, the raw reading, the confidence and "n of 7 agree"; "Test with image" runs the reader on a picked photo.

### 6.3 Reader and model

- The reader is deterministic: it decodes digits by their segments, with no trained model. It is tested on seeded synthetic displays (`test/vision/digit_reader_synth_pure_test.dart`) and on labelled real photos in `test/fixtures/displays/` (`test/vision/digit_reader_test.dart`).
- **Planned, later:** a LiteRT model (`flutter_litert`) as a second opinion per digit box: 11 classes (`0`–`9`, `blank`), grayscale 28 × 48, trained with `tool/train_digit_model.py` on synthetic digits and real crops, exported as `assets/models/digits.tflite`. When the reader and the model disagree, the digit counts as unsure. Record its accuracy on the real-photo test set in `TESTING.md`.

### 6.4 Fallback

If the reader cannot start (or, later, the model file is missing or fails to load), the app must still work through the keypad and show *"Camera reading is not available on this phone."*

---

## 7. Voice input (P1)

- Package: `speech_to_text`. It is meant for short phrases, which suits this use.
- Push-to-talk button. Stop after the phrase ends.
- Languages: English (India) and Hindi (India). Use what the phone has installed.
- Show the heard text before using it. The user can edit it.
- If speech is not available, hide the mic button and keep the keypad.
- Used for: rate phrases (5.2) and spoken readings in the scale check, such as *"two thirty"* or *"do sau tees"*.

---

## 8. Live Watch (P3, P4)

Runs on the stream of camera readings from section 6.

| Check | Priority | Rule | Message |
|---|---|---|---|
| Start at zero | P3 | Before goods are placed, the stable reading must be 0 for at least 1 second | *"The scale did not start at 0."* |
| Stable reading | P3 | Only accept a reading after it has been stable for 1 second | *"Wait, the reading is still changing."* |
| Changed after settling | P4 | After a reading is accepted, if the display changes by 2 steps or more within 3 seconds and the user did not tap "Goods changed" | *"The reading changed after it settled. Ask to weigh again."* |

Live Watch never accuses the shop. It only asks the user to check again.

---

## 9. Trust Map (P2)

### 9.1 What it is

A shared map of shops, built from customers' scale checks. One check alone proves little. Many checks from different customers show a pattern, like reviews on a map, but based on measurements instead of opinions.

**Wording rule:** the map shows facts, never accusations. It never says "fraud", "cheat" or "dishonest".

### 9.2 Labels

| Label | Colour and icon | Text on the map |
|---|---|---|
| `PASSING` | Green, check icon | "Passed customer checks" |
| `MIXED` | Grey, dash icon | "Mixed results" |
| `DIFFERENCES` | Amber, alert icon | "Recent checks found differences" |
| `NOT_ENOUGH` | Light grey, dot | "Not enough checks yet" |

Always show the icon and text as well as the colour. Under the label, show `"<green> of <total> checks passed"` and the date of the latest check.

### 9.3 Which checks count

Only checks from the **last 60 days** count. For each shop, the server counts:

| Value | Meaning |
|---|---|
| `distinctUsers` | Number of different users with at least one counted check |
| `green` | Counted GREEN checks |
| `yellow` | Counted YELLOW checks, plus RED checks the user did not confirm with a second test |
| `red` | Counted RED checks confirmed by a second test |
| `redUsers` | Number of different users with at least one counted confirmed RED |

### 9.4 Label rule

Check in this order. Use whole-number maths, never division, so results are exact.

```text
decided = green + red
total   = green + yellow + red

1. distinctUsers < 5                                       → NOT_ENOUGH
2. redUsers >= 3 AND decided > 0 AND red × 10 >= decided × 3 → DIFFERENCES
3. green >= 5 AND green × 10 >= decided × 9 AND redUsers <= 1 → PASSING
4. otherwise                                              → MIXED
```

**Why these numbers**
- **5 different users** before any label, so one person cannot label a shop.
- **3 different users with a confirmed RED**, and at least 30% of decided checks RED, before "differences". One angry customer, or one bad test, is never enough.
- **One RED user is allowed** on a PASSING shop, because a single test can be wrong.

Expected results: `test/fixtures/trust_label_cases.json`, made by `tool/reference_trust_map.py`.

### 9.5 Who can add a check

The app checks these before sending, and the server checks them again:

| Rule | Value | Result if broken |
|---|---|---|
| GPS accuracy | 50 m or better | `GPS_NOT_ACCURATE`: *"Location is not accurate. Move near a window or outside and try again."* |
| Distance from the shop's pin | 100 m or less | `TOO_FAR_FROM_SHOP`: *"You need to be at the shop to add a check."* |
| Submissions per user per day | at most 20, across all shops | `DAILY_LIMIT` |
| Counted checks per user, per shop, per day | 1 (India time) | Later checks are saved but not counted: `ALREADY_COUNTED_TODAY` |

Distance is the great-circle (haversine) distance in metres. Expected results: `test/fixtures/map_eligibility_cases.json`.

### 9.6 Server-side checks

All writes go through one database function, `submit_map_check`, called with `supabase.rpc`. The app cannot write to the tables directly.

The function:
1. Takes the raw readings `P`, `A`, `G`, `T`, `d`, the `confirmed` flag, the shop id and the user's GPS position and accuracy.
2. **Recomputes the status** with the same rules as section 4. Any status sent by the app is ignored.
3. Rejects readings that fail section 4.2 validation.
4. Applies the rules in section 9.5.
5. Saves only the **distance** to the shop and the accuracy. **It never saves the user's own location.**
6. Returns `{accepted, counted, reason, status}`.

### 9.7 Accounts and privacy

- Each phone signs in with `supabase.auth.signInAnonymously()` the first time the user opens the map. No name, phone number or email.
- Turn on CAPTCHA protection for anonymous sign-ins in Supabase before any public release.
- Other users never see who made a check. The map shows only totals.
- A user can see and delete their own map checks from History.
- Before the first upload, show once: *"Your check's readings and the shop will be shared on the map. Your name and location are never shared."* with **Share** and **Not now**.

### 9.8 Adding a shop

- The user taps **Add shop** while standing at it. The pin uses their current GPS position, which they can drag up to 30 m.
- Shop name: 2 to 60 characters. Optional area or market name.
- **Duplicates:** if a shop already exists within 30 m with a similar name (same letters after lowercasing and removing spaces and punctuation), or any shop within 10 m, show *"Is it one of these?"* first.
- Shops added during testing are marked `is_test = true` and show a **"Test"** tag. The demo must never show made-up shops as real.

### 9.9 Screens

| Screen | Contents |
|---|---|
| **Map** | Map with shop markers (icon + colour), the user's position, **Add shop** button, and a **List** toggle that shows shops sorted by distance |
| **Shop card** | Name, area, label, "X of Y checks passed", latest check date, **Check this shop's scale** button, and the line *"Based on customer checks with SahiTaul. Not an official inspection."* |
| **After a scale check** | If the user is near a shop on the map: **Add to Trust Map** button, with the shop already picked |
| **My map checks** | In History: the user's own map checks, each with delete |

### 9.10 Map tiles

- Use `flutter_map` with OpenStreetMap tiles for the prototype.
- Follow the OpenStreetMap tile policy: show the attribution on the map at all times, send a User-Agent that names the app (`SahiTaul/<version>`), use the normal HTTPS tile address, keep the cache and never download tiles in bulk or for offline use.
- Before a public release, move to a paid or self-hosted tile provider.

### 9.11 Offline

- If there is no internet, save the map check in a local `pending_map_checks` table and show *"Will be added when you're online."*
- Retry when the app opens and every 5 minutes while open, up to 5 tries. Send the original check time and GPS data; the server still applies all rules.
- The map itself needs internet. Without it, show *"Map needs internet. Your checks still work."*

### 9.12 Database

```sql
create table shops (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 60),
  area text,
  lat double precision not null,
  lng double precision not null,
  is_test boolean not null default false,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

create table map_checks (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references shops(id) on delete cascade,
  user_id uuid not null references auth.users(id),
  p_g real not null, a_g real not null, g_g real not null, t_g real not null,
  step_g int not null,
  confirmed boolean not null,
  status text not null check (status in ('GREEN','YELLOW','RED')),
  counted boolean not null,
  distance_m real not null,
  accuracy_m real not null,
  checked_at timestamptz not null,
  created_at timestamptz not null default now()
);
```

- `shop_stats(window_days int default 60)` returns, for each shop, the five values in section 9.3. The app turns them into a label with the rule in 9.4.
- **Access rules (row level security):**
  - Anyone signed in can read `shops` and `shop_stats`.
  - Users can read and delete **only their own** rows in `map_checks`.
  - Nobody can insert into `map_checks` directly; only `submit_map_check` can.
  - Shops are added through a `add_shop` function that applies section 9.8.

### 9.13 Demo plan

- Each team member uses their own phone and anonymous account.
- Mark 2 or 3 real test locations as test shops, for example a kitchen scale at home or college.
- Live on stage: one phone adds a check, and the shop's count updates on another phone.
- Never add fake checks to make a label appear. If a shop has fewer than 5 users, it honestly shows "Not enough checks yet".

### 9.14 Later, not now

Shop accounts and claiming, private notice to a shop before a public "differences" label, shop replies, a Verified Shop badge, and the area price board.

---

## 10. Screens

| Screen | Contents |
|---|---|
| **Setup** | Phone weight keypad, optional note, language (English, Hindi, both), cover reminder |
| **Home** | Phone weight badge with edit button. Two large cards: *Check bill* and *Check scale*. Last 3 history items. |
| **Check bill** | Camera preview with guide box and torch, reading pill with edit button, mic button, rate field, total, *Save bill* |
| **Check scale** | Step 0: choose step `d`, kg or g, hygiene tip (*"Use a clean bag and make sure the scale shows 0"*). Steps 1–3 for `A`, `G`, `T`, each by voice, keypad or camera. Camera is not offered for steps 1 and 3, because the phone is on the scale. |
| **Result** | Coloured banner, plain-language line, breakdown (`P`, `A`, `G`, `T`, `k` as %, `b`, about `W`, overcharge), large step warning, *Test again*, *Save* |
| **History** | Two tabs: Bills (with total spent) and Scale checks |

**Colours:** GREEN `#16A34A`, YELLOW `#D97706`, RED `#DC2626`. Always show the word as well as the colour.

**Every number field** has a large keypad. Every screen works with no camera and no voice.

---

## 11. Data

Personal bills and checks: SQLite, stored only on the phone. Trust Map data: Supabase, see section 9.12.

```sql
CREATE TABLE phone_profile (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  weight_g INTEGER NOT NULL,
  note TEXT,
  updated_at INTEGER NOT NULL
);

CREATE TABLE bills (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  item TEXT,
  weight_g REAL NOT NULL,
  rate_per_kg REAL NOT NULL,
  total_rupees REAL NOT NULL,
  weight_source TEXT NOT NULL CHECK (weight_source IN ('camera','voice','keypad')),
  created_at INTEGER NOT NULL
);

CREATE TABLE scale_checks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  p_g REAL NOT NULL, a_g REAL NOT NULL, g_g REAL NOT NULL, t_g REAL NOT NULL,
  step_g INTEGER NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('GREEN','YELLOW','RED')),
  confirmed INTEGER NOT NULL DEFAULT 0,
  k REAL NOT NULL, b REAL NOT NULL,
  est_weight_g REAL,
  overcharge_rupees REAL,
  created_at INTEGER NOT NULL
);
```

Camera frames are never saved.

Also add a local `pending_map_checks` table for the offline queue (section 9.11).

---

## 12. Non-functional requirements

| Area | Requirement |
|---|---|
| Speed | App opens in under 2 seconds on a mid-range phone. Camera reading shows within 1 second of pointing. |
| Smoothness | Digit reading never blocks the UI thread. |
| Offline | Bill check and scale check fully work in airplane mode with the keypad. Only the Trust Map needs internet. |
| Permissions | Ask for camera and microphone only when first needed. If denied, the keypad still works. |
| Text | Simple English and Hindi. No word "fraud" or "cheat" anywhere in the app. |
| Accessibility | Tap targets at least 48 dp. Results readable without colour. |

---

## 13. Build phases and done criteria

| Phase | Build | Done when |
|---|---|---|
| **1** | `lib/core/` (scale check, bill, rate parser, Hindi numbers) | All core tests in `TESTING.md` §3 pass |
| **2** | Screens, keypad flows, SQLite history | Widget tests §5 pass; full flow works on a real phone with typed numbers |
| **3** | Voice input | Manual voice checks §7.2 pass |
| **4** | Camera digit reader and model | Digit tests §4 meet their targets |
| **5** | Trust Map (P2) | Trust Map tests §3.6, §3.7, §6.1 (server), the map widget tests in §5 and manual checks §7.5 pass |
| **6** | Live Watch (P3) | Live Watch tests §3.5 and manual checks §7.3 pass |
| **7** | Real scale testing and demo video | Manual test sheet §7.1 filled in with real results |

---

## 14. Open questions for the team

1. Which kitchen scale do we buy, and does it have a **CAL** mode to set it wrong on purpose for the demo?
2. Do we show the bill total rounded to the nearest rupee as well as the exact amount?
3. Which phone do we test on before the finale?
4. Who owns the Supabase project, and is CAPTCHA set up for anonymous sign-ins?
5. Which 2 or 3 test shop locations do we use for the map demo?