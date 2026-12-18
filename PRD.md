# PRD — SahiTaul

**Your phone checks the shop's weighing scale and your bill.**

| | |
|---|---|
| **Team** | Team Garuda |
| **Platform** | Android, Flutter (Dart) |
| **Event** | iQOO Builders Cup – India Edition, prototype round |
| **Companion files** | `TESTING.md`, `test/fixtures/*.json`, `tool/reference_scale_check.py` |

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
- Login, cloud sync, sharing results with shops or the public
- iOS

---

## 2. Priorities

Build in this order. Do not start a lower priority until the higher one passes its tests.

| Priority | Feature | Why |
|---|---|---|
| **P0** | Scale check maths, bill maths, rate parser, keypad entry, all screens, local history | The app must work end to end with typed numbers |
| **P1** | Voice input for rate and readings | Hands-free use at the shop |
| **P1** | Camera digit reader (on-device) | The main AI feature |
| **P2** | Live Watch: start-at-zero and stable-reading checks | Gives the camera a job typing cannot do |
| **P3** | Live Watch: reading changed after it settled | Nice to have |

---

## 3. Architecture rules

```text
lib/
├── core/        Pure Dart only. No Flutter imports. All maths and parsing.
│   ├── scale_check.dart
│   ├── bill.dart
│   ├── rate_parser.dart
│   ├── hindi_numbers.dart
│   └── live_watch.dart
├── vision/      Camera frames → digit reading (OpenCV + LiteRT)
├── voice/       speech_to_text wrapper → plain text
├── data/        SQLite (sqflite) storage
├── ui/          Screens and widgets
└── main.dart
test/            Unit and widget tests
test/fixtures/   Golden JSON files and labelled images
integration_test/
tool/            Reference script and model training script
```

**Rules**

1. `lib/core/` has no Flutter, camera, voice or database code, so it can be tested in milliseconds.
2. Every AI result (digit reading, voice text) is shown to the user and can be corrected before the maths uses it.
3. Use only these packages unless the team agrees to add one: `camera`, `opencv_dart`, `flutter_litert`, `speech_to_text`, `sqflite`, `path`, plus Flutter's own `integration_test` and `flutter_test`.
4. Use Flutter's built-in `ChangeNotifier` or `ValueNotifier` for state. No extra state library.
5. Do not use `tflite_flutter`. It is discontinued; use `flutter_litert`.
6. Android `minSdk` is 24 (required by `flutter_litert`).
7. No network calls from app code. Android's speech service may use the network by itself; the keypad must always work without it.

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
Camera frame (YUV) → crop the guide box → grayscale
→ OpenCV: contrast boost, threshold, split into digit boxes, find the decimal point
→ LiteRT model: classify each digit box (0–9, blank)
→ join digits and decimal point → number
→ vote across recent frames → stable reading
```

1. **Guide box:** a fixed rectangle on screen. The user lines the display up inside it. Process only that crop.
2. **Frame rate:** process at most 5 frames per second. Run the model in a background isolate (`IsolateInterpreter` in `flutter_litert`) so the screen never freezes.
3. **Voting:** keep the last 7 readings. A value is **stable** when at least 5 of the 7 agree.
4. **Units:** support kg displays with 3 decimals (`1.100`) and gram displays without decimals (`1100`). The user picks kg or g once per scale. Convert to grams inside the app.
5. **Confidence:** if the model's lowest digit score is under 0.8, or no value is stable within 3 seconds, show *"Can't read clearly. Type the number."* and open the keypad.
6. **Torch:** toggle button, off by default.

### 6.3 Model

- Small image classifier, 11 classes (`0`–`9`, `blank`), grayscale input of 28 × 48 pixels.
- Train it with `tool/train_digit_model.py` on:
  - synthetic digits drawn with a free seven-segment font, with blur, glare, tilt and noise added;
  - real digit crops photographed by the team, labelled by file name.
- Export as `assets/models/digits.tflite`. Record its accuracy on the real-photo test set in `TESTING.md`.

### 6.4 Fallback

If the model file is missing or fails to load, the app must still work through the keypad and show *"Camera reading is not available on this phone."*

---

## 7. Voice input (P1)

- Package: `speech_to_text`. It is meant for short phrases, which suits this use.
- Push-to-talk button. Stop after the phrase ends.
- Languages: English (India) and Hindi (India). Use what the phone has installed.
- Show the heard text before using it. The user can edit it.
- If speech is not available, hide the mic button and keep the keypad.
- Used for: rate phrases (5.2) and spoken readings in the scale check, such as *"two thirty"* or *"do sau tees"*.

---

## 8. Live Watch (P2, P3)

Runs on the stream of camera readings from section 6.

| Check | Priority | Rule | Message |
|---|---|---|---|
| Start at zero | P2 | Before goods are placed, the stable reading must be 0 for at least 1 second | *"The scale did not start at 0."* |
| Stable reading | P2 | Only accept a reading after it has been stable for 1 second | *"Wait, the reading is still changing."* |
| Changed after settling | P3 | After a reading is accepted, if the display changes by 2 steps or more within 3 seconds and the user did not tap "Goods changed" | *"The reading changed after it settled. Ask to weigh again."* |

Live Watch never accuses the shop. It only asks the user to check again.

---

## 9. Screens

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

## 10. Data

SQLite, stored only on the phone.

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

---

## 11. Non-functional requirements

| Area | Requirement |
|---|---|
| Speed | App opens in under 2 seconds on a mid-range phone. Camera reading shows within 1 second of pointing. |
| Smoothness | Digit reading never blocks the UI thread. |
| Offline | Bill check and scale check fully work in airplane mode with the keypad. |
| Permissions | Ask for camera and microphone only when first needed. If denied, the keypad still works. |
| Text | Simple English and Hindi. No word "fraud" or "cheat" anywhere in the app. |
| Accessibility | Tap targets at least 48 dp. Results readable without colour. |

---

## 12. Build phases and done criteria

| Phase | Build | Done when |
|---|---|---|
| **1** | `lib/core/` (scale check, bill, rate parser, Hindi numbers) | All core tests in `TESTING.md` §3 pass |
| **2** | Screens, keypad flows, SQLite history | Widget tests §5 pass; full flow works on a real phone with typed numbers |
| **3** | Voice input | Manual voice checks §7.2 pass |
| **4** | Camera digit reader and model | Digit tests §4 meet their targets |
| **5** | Live Watch (P2) | Live Watch tests §3.5 and manual checks §7.3 pass |
| **6** | Real scale testing and demo video | Manual test sheet §7.1 filled in with real results |

---

## 13. Open questions for the team

1. Which kitchen scale do we buy, and does it have a **CAL** mode to set it wrong on purpose for the demo?
2. Do we show the bill total rounded to the nearest rupee as well as the exact amount?
3. Which phone do we test on before the finale?