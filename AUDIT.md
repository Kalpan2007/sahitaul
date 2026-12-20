# AUDIT — SahiTaul (state of `main` at commit `5979185`)

Audited against `PRD.md` and `TESTING.md`. All line numbers refer to commit `5979185`.

---

## 0. Environment blockers (found before any code was read)

| # | Finding | Effect |
|---|---|---|
| E1 | Flutter SDK was missing at `K:\flutter_windows_3.41.1-stable` (the folder on `PATH`). Re-installed Flutter 3.41.1 / Dart 3.11.0 at that path. | — (fixed) |
| E2 | **`flutter test` cannot start on this machine.** `opencv_dart` → `dartcv4 2.2.2` has a native-assets build hook (`dartcv4/hook/build.dart`) that compiles OpenCV for the *host* with CMake + MSVC. Neither is installed. Even `dart test test/core` triggers it. | No test in the repo can run here until CMake + Visual Studio Build Tools (C++ workload) are installed. |
| E3 | `ANDROID_HOME=K:\Android` does not exist. No Android SDK/NDK on this machine. | Cannot build an APK or run on a phone from this machine. |
| E4 | **`test/fixtures/` does not exist** (no `golden_scale_cases.json`, `bill_cases.json`, `rate_parser_cases.json`, no `displays/` images). `tool/reference_scale_check.py` and `tool/train_digit_model.py` do not exist either. Not in git history. | The golden tests in `TESTING.md` §3.1, §3.3, §3.4 and the digit tests in §4 cannot be run as specified. |

Workaround used for verification: pure-Dart code (`lib/core/`) is copied into a scratch package that depends only on `package:test` and run with `dart test`. This proves the logic, but it is **not** the `flutter test` run that `TESTING.md` §1.3 requires.

### Command results

| Command | Result |
|---|---|
| `flutter pub get` | OK. 40 packages have newer incompatible versions. `camera 0.11.4`, `opencv_dart 2.2.2`, `speech_to_text 7.4.0`, `sqflite 2.4.2` resolved (CLAUDE.md lists newer minimums). |
| `flutter analyze` | **30 issues: 0 errors, 10 warnings, 20 infos.** Warnings: unused imports (`ui/theme/scale_check_diagrams.dart:2`, `ui/widgets/numeric_keypad.dart:3`), unused locals (`ui/theme/scale_check_diagrams.dart:364`, `ui/widgets/guide_box_overlay.dart:205`), unused element (`ui/theme/app_typography.dart:23`), dead code (`ui/widgets/scale_status_banner.dart:37`, `utils/app_theme.dart:174,186,198`). Infos: deprecated `window`/`MediaQueryData.fromWindow` (`ui/theme/app_spacing.dart:121-129`), `sort_child_properties_last` ×7 (`ui/theme/app_animations.dart`), private type in public API (`ui/theme/app_theme.dart:690`), `sized_box_for_whitespace`. |
| `flutter test` | **Fails to build** (E2): `Building native assets failed … Failed to find cmake`. 0 tests run. |
| `dart test` on a copy of `lib/core` + `test/core` | 124 / 124 pass, but these tests check the **old** formulas and parser contract, not the PRD (see §1). |
| `dart format --set-exit-if-changed` | Not run yet. Most files use long lines and would be reformatted. |

---

## 1. Feature table

Status: **W** Working · **P** Partly working · **B** Broken · **M** Missing

| PRD § | Feature | Status | Evidence |
|---|---|---|---|
| 4.2 | Validation + error codes | **M** | `lib/core/scale_math.dart:52-111` has no validation. P=50, A=0 or T<G all return a status. No `PHONE_WEIGHT_OUT_OF_RANGE` / `READING_NOT_POSITIVE` / `READINGS_INCONSISTENT`. |
| 4.3–4.4 | k, b, decision rule | **P** | `scale_math.dart:54-91`. Comparing `|k-1|` to `d/P` is algebraically the same as `|added-P|` to `d`, but it uses division and **no `eps`**, so values exactly on a limit (e.g. "exactly 2 steps off" → YELLOW) can flip. |
| 4.5 | Estimated weight W, overcharge | **B** | `scale_math.dart:68-76`: W is computed for every status (PRD: GREEN → `G`, YELLOW → `null`). No rounding to 0.1 g / 2 dp. Overcharge is `0` instead of `null` when there is no rate. |
| 4.6 | Large step warning | **P** | `ScaleMath.largeStepWarning` exists (`:107`) but is not part of the result; the result screen never shows it. |
| 4.7 | Second test | **B** | `check_scale_screen.dart:946-960`: RED → GREEN shows **GREEN** (PRD: final YELLOW, "The two tests did not agree"). No Skip → "not confirmed". |
| 4.8 | Plain-language explanation | **B** | `scale_math.dart:94-97` is a technical sentence ("Fixed offset: 12.0 g"), not the PRD sentences. |
| 5.1 | Bill formula + checks | **P** | `lib/core/bill_math.dart:8` — no rounding, no `WEIGHT_NOT_POSITIVE` / `WEIGHT_OUT_OF_RANGE` / `RATE_NOT_POSITIVE`. No `1.100 kg × ₹40/kg` line in UI. |
| 5.2 | Rate parser | **B** | `lib/core/rate_parser.dart`. Contract differs: returns `ratePerKg: 0` instead of `EMPTY_INPUT` / `NO_PRICE_FOUND` (`:252`); item comes from a fixed glossary (`:236-245`), not "words before the first number"; no `unitAssumed`; `dedh`/`dhai` are treated as **weights 1500/2500 g** (`:180-185`) instead of ×1.5/×2.5 multipliers; Hindi numbers cover only ~30 words (`:50-58`), no Devanagari words, no compounds (`do sau`). |
| 5.2 | `hindi_numbers.dart` | **M** | File does not exist. |
| 5.3 | Phone weight setup | **B** | `setup_screen.dart:96-108` only rejects `<= 0`, so **50 g is saved**. Keypad allows decimals (`:70`; PRD: whole grams). Keypad path saves silently with no message when out of range (`:83`). Language list has `bn-IN` (Bengali) labelled "En / हिं" (`:30`). |
| 6 | Camera digit reader | **B** | No reading can ever be produced. Root cause in §2.2. |
| 6.3 | Model | **B** | `assets/models/seven_segment.tflite`: input 64×64, 11 classes `0-9` + `.`, **no `blank` class**, synthetic-only training (`model/export_seven_segment_tflite.py`). PRD: 28×48, `0-9` + `blank`, `digits.tflite`, `tool/train_digit_model.py`. |
| 6.4 | Model-missing fallback message | **M** | Errors are only `debugPrint`ed (`ui/widgets/camera_scanner_view.dart:180`). |
| 7 | Voice input | **B** | Root cause in §2.1. |
| 7 | Hide mic if speech unavailable | **M** | Button is always shown. |
| 8 | Live Watch (P2/P3) | **M** | No `live_watch.dart`. |
| 9 | Screens: Setup, Home, Check bill, Check scale, Result, History | **P** | All exist and navigate. Issues: Save bill requires an item name (`check_bill_screen.dart:536`; PRD item optional). Result shows W for YELLOW. No "Per kg?" prompt. No skip of the second test. |
| 9 | Keypad on every number field | **P** | Present for weight, rate and readings. Missing for the rate-from-voice correction path. |
| 10 | SQLite schema | **P** | `data/database_helper.dart:65-102` uses different column names than PRD §10, has no `weight_source`, no `est_weight_g`, no `CHECK` constraints; `estimated_overcharge` is read back as `0.0` when `NULL` (`scale_check_repository.dart:52`). |
| 11 | Ask for permissions only when needed | **B** | `CheckBillScreen.initState` → `ScanProvider.initializeVoice` → `Permission.microphone.request()` on screen open (`voice_rate_service.dart:88`). |
| 11 | No network | **P** | `AndroidManifest.xml` requests `INTERNET`, plus unneeded `READ/WRITE_EXTERNAL_STORAGE` and `FOREGROUND_SERVICE_*`. |
| 11 | No "fraud"/"cheat" text | **W** | Only in a code comment (`ui/theme/app_colors.dart:21`), not in UI text. |
| 3 | Package rules | **B** | `provider` (state library, PRD §3.4), `permission_handler`, `path_provider` are not in the allowed list (§3.3). |

---

## 2. Root causes of the known problems

### 2.1 Voice: text is shown but not saved, and "Next" stays disabled

The heard text is shown because **partial** results reach the screen. The **final** result never reaches any code that saves it. There are four separate defects; any one of them is enough to break the flow.

1. **The final result is dropped inside the service.**
   `lib/voice/voice_rate_service.dart:212` — `_onSpeechResult` returns early when `!_isListening`.
   `:271-283` — `_onSpeechStatus` sets `_isListening = false` on the `notListening` / `done` status.
   On Android, `speech_to_text` reports `notListening`/`done` **before** it delivers the `finalResult == true` callback. So the final result arrives while `_isListening` is already false and is thrown away. `VoiceRateResult` is never emitted.
   Also `_stopListeningInternal()` (`:303-311`) calls `_speech.stop()`, which itself triggers the final result → also dropped.

2. **Scale-check screen saves only in `onDone`, which can never fire.**
   `lib/ui/screens/check_scale_screen.dart:586-611` (steps 1 and 3) and `:713-733` (step 2) save the reading in the `onDone:` handler of the stream returned by `ScanProvider.startListening`.
   That stream is `_voiceService!.events.map(...).where(...)` (`lib/providers/scan_provider.dart:100-119`), built on a **broadcast `StreamController` that is only closed in `dispose()`** (`voice_rate_service.dart:55, 365`). So `onDone` never runs, `_readingA/_readingG/_readingT` stay `0`, and `_canProceed()` (`check_scale_screen.dart:867-880`) keeps **Next disabled**.
   Even if it ran, the regex at `:595` needs digits followed by `g/grams/kg/kilo`. Spoken readings like "two thirty", "do sau tees" or a bare "230" would not match.

3. **Bill screen applies voice results only while listening.**
   `lib/ui/screens/check_bill_screen.dart:198-204` applies `lastParsedRate` only `if (scanProvider.isListening && …)`. The provider sets `_isListening = false` on the final event (`scan_provider.dart:109`), so the final parse is never applied. Only a partial parse may stick.
   This block also runs on every build and schedules a `setState` in a post-frame callback, so the screen rebuilds every frame while listening.

4. **Bill "Save" needs an item name the parser often cannot give.**
   `check_bill_screen.dart:534-537` enables Save only when `_itemName` is non-empty. `_itemName` is filled from voice only when the item is in the fixed glossary (`:73`, `rate_parser.dart:236-245`). "Bhindi 60 rupees" works; "Lauki 60 rupees" leaves Save disabled. PRD §5.2 allows `item: null`.

Smaller voice defects:
- Locale is lower-cased to `en-in` / `hi-in` (`voice_rate_service.dart:331-340`). Android recognisers expect `en_IN` / `en-IN`; lower-case may silently fall back to the default language.
- A 5 s / 8 s timer (`:193`) emits an error even after good partials were received.
- Every `startListening` adds another `map` listener to the broadcast stream and none is cancelled (`scan_provider.dart:100`).
- Mic permission is requested when the screen opens, not when the mic is tapped.

### 2.2 Scanner: shows something but never captures

Traced frame by frame. **No frame ever produces a reading.** There are two independent fatal defects (A, B); each alone is enough. Even with both fixed, defects C–F mean the reading would be garbage and would never pass the vote.

**A. Isolate replies go to a closed port → the first frame hangs forever → all later frames are dropped.**
- `lib/vision/frame_processor.dart:262-264` (`FrameProcessor.initialize`) — `await _receivePort!.first`. Taking `.first` of a `ReceivePort` cancels its subscription, which **closes the port**.
- The isolate sends every result to that original port (`frame_processor.dart:51`: `sendPort.send(output)`), which is now closed, so every result is dropped.
- `processFrame` (`:267-283`) creates a new `responsePort` but **never sends `responsePort.sendPort` to the isolate**, so `await responsePort.first` never completes.
- `ui/widgets/camera_scanner_view.dart:186` runs this inside `FrameThrottle.run`. `FrameThrottle` (`flutter_litert-4.5.0/lib/src/util/frame_throttle.dart:39-47`) clears its busy flag only when the task finishes. The task never finishes, so the throttle stays busy and **drops every later frame**.
- `lib/vision/ocr_inference.dart:274, 288-291` has the identical bug.
- Result: `liveCandidate` / `stabilizedWeight` never emit. "Capture" (`camera_scanner_view.dart:213-229`) always finds `_liveCandidate == null` and shows "No scale digits found".

**B. The frame conversion throws on every frame.**
- `seven_segment_scanner.dart:69` sends only the Y plane (`image.planes[0].bytes`).
- `frame_processor.dart:76` then reads the UV data *past the end of that buffer* (`yPlane.buffer.asUint8List(ySize, uvSize)`) → `RangeError` on every frame (the camera plugin gives each plane its own buffer).
- Row stride (`bytesPerRow`) is ignored, so even the Y data would be sheared on phones whose stride ≠ width.

**C. Wrong rotation.** `camera_scanner_view.dart:195` passes `rotation?.index ?? 0`. `CameraFrameRotation` is `{cw90, cw180, cw270}` (`flutter_litert …/camera_frame.dart:38`), so `.index` is `0, 1, 2`. The usual back camera (sensor 90°) gets **0 = no rotation**, and 180° gets a 1° rotation. `frame_processor.dart:110-121` also rotates inside the same width/height, which would cut off the corners.

**D. Wrong crop.** The guide box (`camera_scanner_view.dart:194`, `Rect.fromLTWH(0.16, 0.27, 0.68, 0.46)`) is in **screen** coordinates of a short, wide, cover-fitted preview (180–220 px high). It is applied to the **unrotated landscape sensor frame** (`frame_processor.dart:95-107`). The cropped area is not the area inside the box on screen.

**E. No real digit splitting.** The whole crop is squashed to 64×64 (`frame_processor.dart:126`). `ocr_inference.dart:150-162` then cuts 6 fixed 10×48 px slices and classifies each one. The model has **no `blank` class**, so every slice (including empty space) becomes a digit or `.`: the output is always 6 characters of noise.

**F. Vote rule and capture rule are not the PRD's.** `frame_voter.dart`: window 5, lock at 3 matches with ±1 g tolerance (PRD §6.2: 7 frames, ≥5 agree, exact). Once locked it never unlocks (`:42-50`). There is no confidence check (min digit score < 0.8), no 3-second timeout, no keypad hand-off.

**About "it shows some weight":** with A and B in place, no number from the camera can reach the screen in this commit. The numbers the team saw must come from another path: the weight pill (`check_bill_screen.dart:243-286`) shows keypad/voice values, and the step-2 pill shows the keypad value. The debug overlay planned in §4 will show per-frame output on a real phone, so this can be checked.

**About testing on a laptop screen:** even after fixes, a photo of a scale shown on a laptop screen is harder than a real LED/LCD display. Screen refresh causes moiré stripes and flicker, and glossy panels add glare. Expect lower accuracy there; real displays are the target.

---

## 3. Other bugs, risks and code quality

| Sev | Where | Problem |
|---|---|---|
| High | `test/widget_test.dart` | Pumps the real app → `DatabaseHelper` → `path_provider`/`sqflite` platform channels → fails under `flutter test`. There are no fake services. |
| High | `ui/widgets/camera_scanner_view.dart` + `vision/seven_segment_scanner.dart:150-151` | Scanner `dispose()` also disposes the camera controller that the widget disposes (`camera_scanner_view.dart:248-253`) → double dispose. Not paused on app lifecycle (CLAUDE.md §4.4). |
| High | `ui/screens/check_bill_screen.dart:243` | Weight is shown with `toStringAsFixed(1)` and a kg reading like `1.100` → 1100 g. Display units are not chosen once per scale (PRD §6.2.4); `ocr_inference.dart:233` guesses kg from "3 decimals". |
| Med | `providers/scan_provider.dart:221-249` | Second, unused "median voter" (`addFrame`) that nothing calls, but `stabilizedWeight` from it feeds the bill weight. |
| Med | `ui/screens/check_scale_screen.dart:904-916` | `_currentStep = 1` is set outside `setState`; readings are cleared before the dialog; step size and rate persist but P is re-read on every run. |
| Med | `data/database_helper.dart:43` | `path_provider` used where `sqflite.getDatabasesPath()` suffices; no migration from v1 if schema changes. |
| Med | `ui/screens/result_screen.dart:103-106` | `popUntil(name == '/home')` works only because Home was pushed by name; fragile. |
| Med | duplicates | Two theme systems (`lib/utils/app_theme.dart`, `lib/ui/theme/*` ~2,000 lines), two `camera_scanner_view.dart` (`lib/vision/`, `lib/ui/widgets/`), two `scale_check_diagrams.dart`, unused `guide_box_overlay.dart` (896 lines), unused barrel `lib/ui/widgets.dart`. |
| Med | `AndroidManifest.xml` | `INTERNET`, storage and foreground-service permissions not needed; Play would flag them, and PRD §3.7 says no network. |
| Low | `lib/core/*` headers | Cite "PRD §2.2–2.4", which no longer exist in the current PRD. |
| Low | `best_model.keras` in repo root, `SahiTaul concept demo.mp4` (4.6 MB) in git | Repo bloat. |
| Low | `pubspec.yaml` | Versions below CLAUDE.md minimums (`camera ^0.11.0` vs `^0.12.2`, `opencv_dart ^2.2.2` vs `^2.3.3`, `speech_to_text ^7.0.0` vs `^7.5.0`, `sqflite ^2.4.2` vs `^2.4.7`). |

---

## 4. Fix plan (priority order)

**P0 — core maths (`lib/core/`, pure Dart)**
1. `scale_check.dart`: validation order and codes, grams-based rule with `eps`, W/overcharge table, rounding, large-step flag, explanation sentences, second-test combiner (RED+RED → RED, RED+other → YELLOW "did not agree", skip → RED "not confirmed").
2. `bill.dart`: rounding, error codes, the `1.100 kg × ₹40/kg` line.
3. `hindi_numbers.dart`: 1–100 Latin + Devanagari, `sau` with `dedh`/`dhai`/plain multipliers.
4. `rate_parser.dart` to the PRD §5.2 contract (`item`, `ratePerKg`, `unitAssumed`, error codes).
5. Tests: TESTING.md §3.1 cases that have known inputs, §3.2 simulation (no fixtures needed), §3.4 Hindi table, §4.3 voting. Golden-file tests load `test/fixtures/*.json` and are **skipped with a written reason until the team adds the files** (E4).

**P0 — typed-number flow**
6. Remove `provider` / `permission_handler` / `path_provider`; plain `ChangeNotifier` + an inherited scope; fakeable services for widget tests.
7. Schema per PRD §10 (DB v2, drop and recreate; prototype data only).
8. Setup 100–400 whole grams with a message; Check bill with optional item; Check scale with skip / confirm / "did not agree"; Result per §4.5–4.8; History with total.

**P1 — voice**
9. Rewrite the service around one `listen` session: keep the last recognised words, treat `done`/`notListening` as the end, emit a single final transcript, ask for the mic only on tap, and hide the mic if unavailable. Fill an editable text field, parse with the §5.2 parser, keep the value after listening stops.

**P1 — scanner**
10. Pure-Dart digit reader core (crop, threshold, split digits, find decimal point, parse, vote 5-of-7) tested on still images; model wrapper with confidence; one isolate with correct request/reply ports; correct rotation and cover-fit crop mapping; Y plane with stride.
11. Debug overlay, debug "Test with image" (system picker through a small platform channel — no new package), 3 s timeout → keypad, haptic on capture, model-missing message.

**P2** Live Watch (`live_watch.dart` + tests §3.5).

**UI/UX redesign** after the above (Phase 3).

### Needs a decision from the team
- **E2/E3:** install CMake + Visual Studio Build Tools (C++) and the Android SDK/NDK on this machine, or run `flutter test` / builds on a teammate's machine.
- **E4:** add `test/fixtures/*.json`, `test/fixtures/displays/*` and `tool/reference_scale_check.py`. They are referenced by PRD/TESTING.md but were never committed.
- **Model:** retraining to the PRD contract (28×48, `blank` class) needs Python + TensorFlow and real digit crops. Until then the reader decodes digits by their segments (see §5) and does not use the existing 64×64 model.

---

## 5. Status after the fixes (branch `fix/audit-and-core`)

| Commit | What |
|---|---|
| `3fc1e0e` | This audit |
| `b64da6a` | P0 core maths per PRD §4–5, §8: scale check, second test, bill, rate parser, Hindi numbers, Live Watch, 5-of-7 voter |
| `aa02b6a` | P0 typed flow + new design: Setup → Bill → 3-step scale check → Result → History; keypad on every number field; 17 widget tests (TESTING §5) |
| `199ab2a` | Voice: final words are never lost; heard text is editable, parsed, saved; Next enables (§2.1 causes 1–4) |
| `1770f11` | Still-image digit reader (pure Dart) + synthetic display tests |
| `e038367` | Live camera reading that captures; debug overlay and "Test with image"; old scanner removed (§2.2 causes A–F) |

**Tests** (run in a copy of the project without `opencv_dart`, see E2):
- Core + vision pure tests: 149 pass, 3 skipped (golden fixtures missing, E4).
- Widget, voice and vision Flutter tests: 51 pass, 2 skipped (no photos in `test/fixtures/displays/` yet).
- `flutter analyze`: no issues.

**Digit reader on synthetic displays** (seeded, `test/vision/digit_reader_synth_pure_test.dart`):

| Set | Exact | Confidently wrong | Unsure (keypad) | Time per frame (PC) |
|---|---|---|---|---|
| Normal, 400 images | 98.5% | 0 | 1.5% | avg 4 ms |
| Hard (glare, dim, blur, ±6° tilt), 200 images | 87.0% | 0.5% (1 image) | 12.5% | avg 4 ms |

Real-photo accuracy is **not measured yet**: there are no photos in `test/fixtures/displays/`. The 90% real-photo target in TESTING §4.2 is still open.

**How the reader differs from PRD §6.2–6.3** (a decision for the team):
- It does not use OpenCV or the LiteRT model. Each digit is decoded by checking which of its seven segments have ink, which gives a confidence score per digit. This is plain, deterministic code that runs in a background isolate and can be unit-tested on this machine.
- `opencv_dart` is still in `pubspec.yaml` but nothing in `lib/` imports it any more. Its build hook is what blocks `flutter test` here (E2). Removing it would unblock local tests and shrink the APK, but it changes the locked stack.
- The LiteRT model can be added later as a second opinion per digit, once it is retrained to the PRD contract.

**Camera timing:** the PRD says "no value stable within 3 seconds → keypad". The 3 s count from the first frame where digits are seen, so time spent aiming the phone does not count. With no digits at all, it gives up after 8 s.

**Not checked on a phone** (no Android SDK here, E3): the live camera path, the debug overlay, "Test with image", and speech recognition. Unit tests cover the logic underneath them: frame crop, rotation, stride, isolate replies, voting and timing, and the voice session.

**Screens versus real displays:** a photo of a scale shown on a laptop screen often reads worse than a real display, because of moiré stripes, refresh flicker and glare. If laptop photos fail while real displays work, that is expected, not a bug. Use "Test with image" with a photo of a real display to check.

**Not done yet**
- Live Watch UI (now P3/P4; the core logic and its tests are done).
- Golden fixtures and photo sets (E4). `test/fixtures/*.json` and `tool/reference_*.py` from sahitaul-prd are still not in the repo; the golden tests skip with that reason and run as soon as the files are added.

## 6. Branch `audit-and-trust-map`

The branch `fix/audit-and-core` was renamed (it was never pushed).

| Commit | What |
|---|---|
| `6e898f8` | PRD and TESTING with Trust Map; `Testing.md` → `TESTING.md` |
| `30df376` | `opencv_dart` removed (E2 fixed: `flutter test` runs in place); PRD §3, §6 describe the seven-segment decoder; model and demo video out of git |
| `2f599ea` | Trust Map rules in `lib/core/trust_map_rules.dart` + TESTING §3.6, §3.7 tests |
| `bfa17bd` | Database: migration, `submit_map_check`, `add_shop`, `shop_stats`, RLS, pgTAP tests |
| `2900278` | App: map, shop card, add shop, consent, offline queue, My map checks; 15 widget tests |

**Additions beyond PRD §9** (please confirm):
- `submit_map_check` also refuses a step size outside 1/2/5/10/20 g (`STEP_NOT_ALLOWED`), and `add_shop` refuses a pin more than 30 m from the user (`PIN_TOO_FAR`): PRD §9.8 says the pin can be dragged 30 m, so the server enforces it too.
- The eligibility order is the PRD §9.5 table order (accuracy, distance, daily limit, already counted). Check it against `tool/reference_trust_map.py` once that file is in the repo.
- `tool/gen_sql_scale_tests.dart` (Dart, because Python does not run on this PC) generates 407 pgTAP cases proving the server status equals the app status.
- Offline queue: after 5 failed tries a check stops retrying but is kept; History → My map checks shows it with **Try again**.
- "Add to Trust Map" is shown on every result when the map is set up; it picks the nearest shop within 100 m, or says "You need to be at the shop".

**Not checked on a phone:** GPS, the real map tiles, Supabase over the network. Widget tests use a fake repository, fake GPS and blank tiles. TESTING §6.2 (Trust Map against a test project) and §7.5 are for the team.
