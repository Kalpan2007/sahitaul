# Phone Test Guide — SahiTaul

This guide is for testing SahiTaul on a real Android phone with a real kitchen scale and our cloud Supabase project.

> **Important:** Send screenshots (and screen recordings if helpful) of **every failure**, along with the exact steps you took.

---

## 1. Before you build

1. Pull the latest `audit-and-trust-map` branch:
   ```bash
   git fetch origin
   git checkout audit-and-trust-map
   git pull origin audit-and-trust-map
   ```
2. Get `config/cloud.json` from Kalpan **privately** (never commit or share it on GitHub) and place it at `config/cloud.json` in the repo root.
3. Run `flutter pub get`.

---

## 2. Build and install the debug APK

Connect an Android phone with USB debugging enabled (or build the APK and copy it to the phone):

```bash
flutter build apk --debug --dart-define-from-file=config/cloud.json
```

Install the built APK on your phone:

```bash
flutter install --debug --dart-define-from-file=config/cloud.json
# Or install directly with adb:
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

---

## 3. Test checklist

Fill in the **Result** column for every row (`PASS` / `FAIL` + notes). **Take a screenshot of every failure.**

### 3.1 Typed flow (offline / core)

| # | Test | Steps & Expected | Result |
|---|---|---|---|
| T1 | Phone weight setup | Open app for the first time. Try entering `50` → rejected with message. Enter your real phone+case weight (100–400 g) → saved; Home shows `"Phone: <weight> g"`. | |
| T2 | Bill check (keypad) | Enter weight `1100` g and rate `40` → shows `₹44.00` and `1.100 kg × ₹40/kg`. Save bill (without item name, and with item name) → appears in History. | |
| T3 | Scale check GREEN | Enter phone weight `A`, goods `G`, together `T` on a correct scale (or e.g. `210`, `1000`, `1210`) → GREEN banner and `"OK"`. | |
| T4 | Scale check RED + confirm | Enter rigged readings (e.g. `230`, `1100`, `1330`) → asks to repeat once. Repeat with same readings → final RED. | |
| T5 | Scale check RED + skip | First RED → tap Skip → RED marked `"not confirmed"`. | |
| T6 | History | Open History → both saved bills and scale checks appear. | |

### 3.2 Voice input

Test in a quiet room first, then with background noise:

| # | Test | Steps & Expected | Result |
|---|---|---|---|
| V1 | Mic permission on tap | Open Check Bill → mic permission is only asked when you tap the mic button. | |
| V2 | Rate by voice (English) | Say `"Tomato 40 rupees kilo"` → heard text appears in editable field, rate parses as `₹40/kg`. | |
| V3 | Rate by voice (Hindi/Hinglish) | Say `"Aloo tees rupaye kilo"` or `"Paneer 90 rupees pav"` → parses correctly (`₹30/kg` or `₹360/kg`). | |
| V4 | Edit heard text | Edit the heard text after listening stops → parsed rate updates and stays saved. | |
| V5 | Spoken reading in Scale Check | Say `"230"` or `"two thirty"` in a reading field → number is saved and Next enables. | |

### 3.3 Camera scanner with a real kitchen scale (debug overlay)

Debug builds include a **debug overlay** (showing the crop, processed image, raw reading, confidence, and `n of 7 agree`) and a **"Test with image"** button on the camera screen.

| # | Test | Steps & Expected | Result |
|---|---|---|---|
| C1 | Live read (kg display) | Point at a real scale showing e.g. `1.100` kg inside the guide box → debug overlay shows digits and `5 of 7 agree` (or more) within ~1–3 s, captures `1100 g`. | |
| C2 | Live read (g display) | Switch unit to `g`, point at scale showing e.g. `500` g → reads `500 g` and captures. | |
| C3 | Torch toggle | Tap Torch in dim light → torch turns on and display still reads. | |
| C4 | Timeout fallback | Point camera away from any digits for 8 s (or cover display after digits appear for 3 s) → shows `"Can't read clearly. Type the number."` and opens keypad. | |
| C5 | Test with image | Tap **"Test with image"** and pick a photo of a real scale display → check raw reading and confidence in the debug overlay. | |
| C6 | Real scale test (Scale A vs B) | Weigh your phone alone (`A`), a 1 kg packet (`G`), and both together (`T`) on a real kitchen scale → GREEN on correct scale; RED if calibrated wrong. | |

### 3.4 Trust Map (TESTING.md §7.5)

Use 2–3 phones if available, each with its own anonymous account, and mark test shops with **Test** (`is_test = true`).

| # | Test | Steps & Expected | Result |
|---|---|---|---|
| M1 | Map opens & loads | Open Trust Map → signs in anonymously, loads map tiles, OpenStreetMap attribution is visible. | |
| M2 | Add a test shop | Standing at a spot, tap **Add shop**, mark as test shop → pin is within ~30 m of your real location and shows `"Test"` tag. | |
| M3 | Confirm shop on Add to Trust Map | After a scale check, tap **Add to Trust Map** → shows consent dialog once, then lists shops within 100 m nearest-first with nearest pre-selected; lets you confirm or pick another. | |
| M4 | Check updates count | Add a check from Phone 1 → open/refresh Trust Map on Phone 2 → check count updates; label stays `"Not enough checks yet"` (< 5 users). | |
| M5 | Too far (> 100 m) | Try adding a check from 150 m away → refused with `"You need to be at the shop to add a check."` | |
| M6 | Indoor GPS accuracy | Check indoors → note the GPS accuracy; record whether the 50 m accuracy limit blocks you indoors. | |
| M7 | Offline queue | Turn on Airplane mode, add a check → `"Will be added when you're online."` Turn internet back on → check sends automatically. | |
| M8 | Map without internet | Turn on Airplane mode, open Trust Map → `"Map needs internet. Your checks still work."` | |
| M9 | Delete my check | Open History → My map checks → delete a check → row disappears. | |
