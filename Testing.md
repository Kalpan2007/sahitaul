# TESTING — SahiTaul

How to prove that SahiTaul works. Every rule in `PRD.md` has a test here.

---

## 1. Rules for the coding agent

1. **Write the test first**, from this file, then write the code until it passes.
2. **Never edit files in `test/fixtures/`** to make a test pass. If you think an expected value is wrong, stop and explain why. To change the scale maths, change `tool/reference_scale_check.py` first, regenerate the JSON, and get the team's approval.
3. Before saying a phase is done, run and show the output of:
   ```bash
   dart format --output=none --set-exit-if-changed .
   flutter analyze
   flutter test
   ```
   All three must pass with zero errors.
4. Every bug found later gets a new test that fails before the fix and passes after it.
5. Do not mark a test as skipped without writing the reason in this file.
6. Keep `lib/core/` free of Flutter imports, so `flutter test test/core` runs in seconds.

---

## 2. Test layers

| Layer | Folder | Runs on | Command |
|---|---|---|---|
| Core unit tests | `test/core/` | Computer | `flutter test test/core` |
| Digit reader tests | `test/vision/` | Computer | `flutter test test/vision` |
| Widget tests | `test/ui/` | Computer | `flutter test test/ui` |
| Integration tests | `integration_test/` | Real Android phone | `flutter test integration_test` |
| Manual tests | §7 of this file | Real phone and real scale | By hand, results written in §7 |

---

## 3. Core unit tests

### 3.1 Scale check — golden cases

**File:** `test/core/scale_check_golden_test.dart`

- Load `test/fixtures/golden_scale_cases.json`.
- For each case, call the scale check with `input` and compare with `expected`.
- `status`, `error` and `largeStepWarning` must match exactly.
- `k` must match within 0.0001; `b`, `estimatedRealWeight` and `overchargeRupees` within 0.01.
- `null` must stay `null`.

**Must include these cases (already in the JSON):**

| Case | Expected |
|---|---|
| Correct scale | GREEN, ₹0 |
| Shows 10% extra, 5 g step | RED, about 1,004.3 g, ₹3.83 |
| Always adds 100 g | RED, `b` = 100, ₹4.00 |
| Exactly 2 steps off | YELLOW, no weight or overcharge shown |
| 3 steps off | RED |
| Shows 5% less | YELLOW on its 5 g step |
| 20 g step | large step warning is true |
| `T` less than `G` | `READINGS_INCONSISTENT` |
| Phone weight 50 g | `PHONE_WEIGHT_OUT_OF_RANGE` |
| A reading of 0 | `READING_NOT_POSITIVE` |

> **Skipped until the fixtures exist (2026-12-18):** `scale_check_golden_test.dart`, the golden group in `bill_test.dart` and the golden group in `rate_parser_test.dart` skip themselves when their JSON file is missing. `test/fixtures/` and `tool/reference_scale_check.py` are not in the repository yet (see `AUDIT.md` E4). The tests run automatically once the files are added. Until then, the named cases from the tables in this section are tested inline.

### 3.2 Scale check — simulation test

**File:** `test/core/scale_check_simulation_test.dart`

Simulate many random weighings with a fixed random seed, so the test gives the same result every run.

```text
for each run:
  P = random 180–230 g, W = random 250–3,000 g
  readings = round_to_step(k × x + b) for x in (P, W, W + P)
  result = scaleCheck(P, readings..., d)
```

Use 20,000 runs per row. Required results:

| Scale (`k`, `b`) | Step `d` | Required |
|---|---|---|
| Correct (1.00, 0) | 1, 2, 5, 10, 20 | **0 RED and 0 YELLOW** |
| 10% extra (1.10, 0) | 2, 5 | **100% RED** |
| 20% extra (1.20, 0) | 10 | **100% RED** |
| Adds 50 g (1.00, 50) | 2, 5, 10 | **100% RED** |
| Adds 100 g (1.00, 100) | 20 | **100% RED** |

The reference script gave these results. If Dart gives a different count, the Dart code is wrong.

### 3.3 Bill

**File:** `test/core/bill_test.dart`. Load `test/fixtures/bill_cases.json`. Totals must match to the paisa.

### 3.4 Rate parser

**File:** `test/core/rate_parser_test.dart`. Load `test/fixtures/rate_parser_cases.json`. `item`, `ratePerKg`, `unitAssumed` and `error` must all match.

Also test Hindi numbers alone (`test/core/hindi_numbers_test.dart`):

| Input | Output |
|---|---|
| `tees`, `तीस` | 30 |
| `pachas`, `पचास` | 50 |
| `sau`, `सौ` | 100 |
| `do sau` | 200 |
| `dedh sau` | 150 |
| `dhai sau` | 250 |
| `eighty`, `80` | 80 |
| `blah` | `null` |

Cover every number from 1 to 100 in Latin script and Devanagari with a table test.

### 3.5 Live Watch

**File:** `test/core/live_watch_test.dart`. Feed fake reading streams with timestamps; no camera needed.

| Stream (value at time) | Expected |
|---|---|
| 0 for 1.2 s, then 1,100 steady | Start-at-zero passes; 1,100 accepted after 1 s steady |
| 50 for 2 s, then 1,150 | *"The scale did not start at 0"* |
| 1,080, 1,100, 1,090, 1,100 every 0.2 s | Not accepted: still changing |
| 1,100 accepted, then 1,200 after 1 s, no "Goods changed" tap | *"The reading changed after it settled"* |
| Same as above, but user tapped "Goods changed" | No warning |

---

## 4. Digit reader tests

### 4.1 Test images

Put labelled images in `test/fixtures/displays/`. The file name holds the answer:

```text
<source>_<value>_<unit>_<number>.jpg
real_1100_g_01.jpg        a real photo showing 1100 in grams
real_1.100_kg_03.jpg      a real photo showing 1.100 in kg
synth_0.230_kg_17.png     a synthetic image
```

**Collect at least 60 real photos** from at least 3 different scales:

| Condition | Photos |
|---|---|
| Normal indoor light | 20 |
| Bright light or glare | 10 |
| Dim light | 10 |
| Slight tilt, up to 15 degrees | 10 |
| Readings with a decimal point | 10 |

Real photos are used **only for testing**, never for training, so the score is honest.

### 4.2 Targets

**File:** `test/vision/digit_reader_test.dart`

| Measure | Target |
|---|---|
| Exact value correct on real photos | **at least 90%** |
| Wrong value given with high confidence | **at most 2%** (a wrong answer must usually be flagged as unsure) |
| Exact value correct on synthetic images | at least 98% |
| Time per frame on the test phone | under 150 ms |

Print a table of every wrong image, its expected value and what was read. Record the latest numbers here:

| Date | Model version | Real accuracy | Confident wrong | Synthetic accuracy |
|---|---|---|---|---|
| | | | | |

### 4.3 Voting

Unit test the voting logic with fake frame results:

| Last 7 readings | Stable value |
|---|---|
| 1100 × 7 | 1100 |
| 1100 × 5, 1180 × 2 | 1100 |
| 1100 × 4, 1180 × 3 | none |
| 1100 × 6, unreadable × 1 | 1100 |

---

## 5. Widget tests

**Folder:** `test/ui/`. Use a fake digit reader and a fake voice service.

| Test | Steps | Expected |
|---|---|---|
| First launch | Open app | Setup screen shows |
| Phone weight limits | Enter 50, then 210 | 50 rejected with a message; 210 saved; Home shows "Phone: 210 g" |
| Bill by keypad | Type 1100 g and rate 40 | Shows ₹44.00 and `1.100 kg × ₹40/kg` |
| Bill by fake voice | Fake voice returns "paneer 90 rupees pav", weight 250 | Shows ₹90.00 |
| Unit assumed | Fake voice returns "onion 35" | Shows "Per kg?" |
| Scale check green | Enter 210, 1000, 1210 | GREEN banner and the word "OK" |
| Scale check red then confirm | Enter 230, 1100, 1330 twice | Asks to repeat once, then final RED |
| Red then green | First 230/1100/1330, then 210/1000/1210 | Final YELLOW, "The two tests did not agree" |
| Skip second test | First RED, tap Skip | RED marked "not confirmed" |
| Mixed-up readings | Enter 210, 1000, 900 | "These readings don't fit together" |
| No camera in steps 1 and 3 | Open steps 1 and 3 | Camera option not shown |
| Model missing | Fake reader throws on load | Keypad opens; "Camera reading is not available" |
| History | Save a bill and a check | Both appear in History tabs |
| No banned words | Walk through every screen | The words "fraud" and "cheat" never appear |

---

## 6. Integration tests (real phone)

**Folder:** `integration_test/`. Run with the phone connected:

```bash
flutter test integration_test
```

| Test | Expected |
|---|---|
| Full keypad flow: setup → bill → scale check → history | Completes with no errors |
| Airplane mode, full keypad flow | Completes |
| Camera permission denied | Keypad still works |
| Microphone permission denied | Mic button hidden, keypad works |
| App restart | Phone weight and history are still there |

---

## 7. Manual tests with real hardware

Fill in the "Result" columns with what really happened. Do not write targets in them.

### 7.1 Real scale sheet

**Needed:** two digital kitchen scales. Scale A stays correct. Scale B is set wrong on purpose, for example with its **CAL** mode and a wrong calibration weight. Label Scale B **"Demo only"**. Use a sealed 1 kg packet as the goods.

Run each line 5 times.

| Scale | Step `d` | Expected | GREEN | YELLOW | RED | Notes |
|---|---|---|---|---|---|---|
| A, correct | | GREEN every time | | | | |
| B, set wrong | | RED every time | | | | |
| A with a 100 g weight hidden under the pan, then zeroed | | GREEN (taring removes it) | | | | |
| A not zeroed, showing 50 g at start | | RED, and Live Watch warns | | | | |

### 7.2 Voice

Test in a quiet room and with market-like noise (a busy street or a video playing nearby). 10 tries each.

| Phrase | Quiet: correct / 10 | Noisy: correct / 10 |
|---|---|---|
| "Tomato 40 rupees kilo" | | |
| "Aloo tees rupaye kilo" | | |
| "Paneer 90 rupees pav" | | |
| "250 gram ka 30 rupaya" | | |

### 7.3 Camera and Live Watch

| Test | Expected | Result |
|---|---|---|
| Point at Scale A showing 1.100 kg | Reads 1,100 g within 1 second | |
| Add goods slowly | No reading accepted until stable | |
| Start with the scale not at 0 | Start-at-zero warning | |
| Change the weight after the reading is accepted | "Reading changed" warning (P3) | |
| Torch on in dim light | Reads correctly | |

### 7.4 Performance

| Measure | Target | Result |
|---|---|---|
| Cold start time | under 2 s | |
| Digit reading time per frame | under 150 ms | |
| Screen stays smooth while reading | no visible stutter | |
| Battery used in 10 minutes of camera use | write it down | |

---

## 8. Before submitting

- [ ] `flutter analyze` shows no issues
- [ ] `flutter test` passes, and the output is saved in `docs/test-results.txt`
- [ ] Digit accuracy table in §4.2 is filled in
- [ ] Manual sheets in §7 are filled in with real results
- [ ] App installs and runs on a phone that has never had it before
- [ ] Demo video shows real readings from a real scale
- [ ] README says clearly what works and what is still planned