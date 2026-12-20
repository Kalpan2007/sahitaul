# CLAUDE.md — SahiTaul (सही तौल) Engineering Rules

## 1. Project Identity & Context
- **App Name:** SahiTaul (सही तौल) — Offline Android app that checks a shop's weighing scale and bill using the phone's own physical weight (`P`) as a reference mass.
- **Event:** iQOO Builders Cup – India Edition (FinTech & Commerce track).
- **Team Garuda:** Kalpan Kaneriya, Dax Patel, Kalp Patel.
- **Core Philosophy:** *AI reads the numbers. Plain deterministic Dart maths makes the decision.* Never use an LLM or probabilistic heuristics for financial or scale-check decisions.

## 2. Locked Tech Stack (Do Not Deviate)
- **Framework:** Flutter (Dart SDK >= 3.10, Flutter >= 3.38, Android `minSdk 24`).
- **Camera:** `camera` (`^0.12.2`) with `ImageFormatGroup.yuv420`.
- **Digit reading:** pure-Dart seven-segment decoder (`lib/vision/reader/`) in a background isolate: crop, threshold, digit split, segment decode with per-digit confidence. No OpenCV.
- **On-Device ML:** `flutter_litert` (`^4.5.0`): `FrameThrottle` for camera frames now; a `.tflite` digit model is planned later as a second opinion per digit (PRD §6.3).
- **Voice Input:** `speech_to_text` (`^7.5.0`) supporting `en-IN` and `hi-IN` short phrases.
- **Offline Storage:** `sqflite` (`^2.4.7`) + `path`.
- **Demo Hardware:** ESP32 + HX711 + Load Cell (`demo-scale/`).

## 3. Repository Structure
```text
sahitaul/
├── CLAUDE.md
├── PRD.md
├── ARCHITECTURE.md
├── BUILD_PLAN.md
├── README.md
├── lib/
│   ├── main.dart
│   ├── core/               # Pure Dart math, step-size rules, voice parser (NO Flutter UI imports)
│   ├── data/               # sqflite database, DAOs, local models
│   ├── vision/             # Camera stream, FrameThrottle, frame crop, pure-Dart seven-segment reader
│   ├── voice/              # speech_to_text wrapper + Hindi/English rate extractor
│   └── ui/                 # Screens (Setup, Home, CheckBill, CheckScale, Result, History) & widgets
├── test/
│   └── core/               # Comprehensive unit tests for scale math, rounding limits, and voice parser
├── assets/
│   └── models/             # seven_segment.tflite + labels
├── model/                  # Python training/quantization scripts & dataset notes
└── demo-scale/             # ESP32 + HX711 Arduino sketch with live cheat-mode toggle
```

## 4. Non-Negotiable Engineering Rules
1. **Strict Separation of `lib/core/`:** Files inside `lib/core/` MUST be pure Dart (`import 'package:flutter/...'` is forbidden in `lib/core/`). Every formula and parser rule must have unit tests in `test/core/`.
2. **Keypad Fallback is First-Class:** Every camera digit reading and every voice rate input MUST allow immediate 1-tap manual entry/correction on a custom numeric keypad. The app must be 100% usable even with camera and mic disabled.
3. **Zero False Accusations:**
   - Never display accusatory text like *"Shopkeeper is cheating"* or *"Fraud detected"*. Use neutral phrasing: *"Scale looks wrong"* and show exact numbers + rupee difference.
   - A `RED` scale result requires **two consecutive agreeing tests** before locking in as final (`requiresConfirmation = true` on the first red detection).
4. **Isolate & Frame Discipline:**
   - Never run digit reading or LiteRT inference on the main UI thread.
   - Always gate camera frames with `FrameThrottle` from `flutter_litert` so slow frames are dropped, never queued.
   - Always dispose `CameraController`, `CompiledModel`/`Interpreter`, and `SpeechToText` cleanly on lifecycle pause/dispose.
5. **Offline-First & Zero Media Retention:**
   - Core features must work in Airplane Mode.
   - Never save camera frames or audio recordings to disk. Only store structured bill/check rows in `sqflite`.
6. **flutter_litert & sqflite Specifics:**
   - On Android, `Interpreter` has no GPU delegate; use `CompiledModel.fromAsset/fromBufferWithConfig` (with `Precision.fp32` and CPU fallback) or `XNNPackDelegate`.
   - In `sqflite`, never call `db` inside `db.transaction((txn) ...)`—always use `txn` to prevent deadlocks. Store booleans as `0`/`1` integers.
