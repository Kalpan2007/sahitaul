# BUILD_PLAN.md — 4-Day Sprint Plan (17–20 Dec 2026)

## Day 1 (Today — 17 Dec): Core Engine, Storage & Complete Keypad App
- **Goal:** Working Flutter APK where both *Check Bill* and *Check Scale* work end-to-end with manual keypad input and SQLite persistence.
- **Tasks:**
  1. Initialize Flutter project (`sahitaul`) with `camera`, `opencv_dart`, `flutter_litert`, `speech_to_text`, `sqflite`, `path`.
  2. Implement `lib/core/scale_math.dart`, `lib/core/bill_math.dart`, and `lib/core/rate_parser.dart`.
  3. Write unit tests in `test/core/` verifying `2g/5g/10g/20g` step limits, `RED` double-check rule, and Hindi/English voice strings.
  4. Implement `lib/data/database_helper.dart` (`phone_profile`, `bills`, `scale_checks`).
  5. Build all 6 UI screens (`Setup`, `Home`, `CheckBill`, `CheckScale`, `Result`, `History`) wired to a fast custom numeric keypad.
- **Done When:** `flutter test` passes 100%, and a user can calibrate `P = 210g`, check a bill, and run a 3-step scale check on Android via keypad.

## Day 2 (18 Dec): Camera Preview, OpenCV ROI & LiteRT 7-Segment Reader
- **Goal:** Point camera at a 7-segment scale display and auto-populate stabilized grams.
- **Tasks:**
  1. Build `lib/vision/camera_scanner_view.dart` with guide-box overlay, torch toggle, and `FrameThrottle`.
  2. Implement `opencv_dart` preprocessing (ROI crop, grayscale, thresholding, segment thickening).
  3. Bundle quantized 7-segment `.tflite` model in `assets/models/` and run inference via `flutter_litert`.
  4. Implement 5-frame majority voting (`FrameVoter`) + seamless fallback to keypad if frames disagree.
- **Done When:** App accurately reads a real digital scale display within 3 seconds while keeping 1-tap keypad edit available.

## Day 3 (19 Dec): Voice Rate Input & Guided Scale-Check Polish
- **Goal:** Hands-free item + rate voice entry and frictionless 3-step scale check UX.
- **Tasks:**
  1. Integrate `speech_to_text` (`en-IN` & `hi-IN`) into `CheckBillScreen` and `CheckScaleScreen` (for speaking `A` and `T` while phone is on the scale).
  2. Connect `rate_parser.dart` live partial results to the bill card.
  3. Polish `CheckScaleScreen` with clear visual diagrams for Steps `A`, `G`, `T`, hygiene reminder, and the `RED` double-check confirmation flow.
- **Done When:** Complete bill check takes `< 10 seconds` using camera + voice; complete scale check takes `< 45 seconds`.

## Day 4 (20 Dec): ESP32 Rigged Demo Scale, Real Shop Tests & Submission
- **Goal:** Build physical demo rig, collect real-world test metrics for `README.md`, and record demo video.
- **Tasks:**
  1. Flash `demo-scale/sahitaul_demo_scale.ino` onto ESP32 + HX711 with toggleable Honest / +10% Cheat modes.
  2. Test SahiTaul at 5–10 local vegetable/kirana shops and log real accuracy/false-positive results in `README.md`.
  3. Run 3 full end-to-end rehearsals of the live judge demo (using a second phone as the judge's phone).
  4. Record backup demo video and export clean release APK.
- **Done When:** Zero false `RED` results on honest scales, `>= 95%` detection on the `+10%` rigged scale, and full demo runs cleanly 3 times in a row.
