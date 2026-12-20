# ARCHITECTURE.md — SahiTaul Technical Design

## 1. System Data Flow

```mermaid
flowchart LR
    subgraph Input
        CAM[Camera YUV420 Stream]
        MIC[Microphone STT]
        KEY[Numeric Keypad]
    end
    subgraph Processing[Background Isolate & Native]
        CV[Frame crop + threshold, pure Dart]
        ML[Seven-segment decoder + confidence]
        VOTE[5-of-7 Voter]
        PARSE[Hindi/En Rate Parser]
    end
    subgraph Core[lib/core Pure Dart]
        BILL[Bill Calculator]
        SCALE[Scale Check Engine]
    end
    CAM --> CV --> ML --> VOTE --> OK[User Confirms Number]
    MIC --> PARSE --> OK
    KEY --> OK
    OK --> BILL --> OUT[Result Screen]
    OK --> SCALE --> OUT
    P[(sqflite Profile P)] --> SCALE
    OUT --> DB[(sqflite History)]
```

## 2. Module Responsibilities

### 2.1 Vision & 7-Segment Pipeline (`lib/vision/`)
1. **Capture:** `CameraController` initialized with `ResolutionPreset.medium` (720p is optimal for fast YUV processing) and `ImageFormatGroup.yuv420`.
2. **Throttling & Orientation:** Use `FrameThrottle` and `rotationForFrame` from `flutter_litert`.
3. **ROI Cropping & Cleanup (pure Dart, `lib/vision/`; see PRD §6.2):**
   - Map the UI guide box coordinates using `CoverFitTransform` to crop only the LED display region.
   - Convert to grayscale -> apply CLAHE / adaptive threshold + morphological dilation to connect broken 7-segment bars -> deskew if needed.
4. **Inference (`flutter_litert`):**
   - Run lightweight `.tflite` 7-segment detector/classifier using `CompiledModel` (`Precision.fp32` with CPU fallback) or `XNNPackDelegate`.
   - Parse left-to-right digits + decimal point into grams (auto-detect `kg` vs `g` if decimal has 3 places, e.g., `1.250` -> `1250 g`).
5. **Temporal Consensus (`FrameVoter`):**
   - Maintain a sliding window of the last `5` valid readings.
   - Lock/highlight green when at least `3 of 5` frames match identically. Otherwise display live candidate and allow 1-tap keypad override.

### 2.2 Voice Rate Parser (`lib/voice/` + `lib/core/rate_parser.dart`)
1. `speech_to_text` listens for up to 5 seconds (`SpeechListenOptions(partialResults: true)`).
2. `rate_parser.dart` normalizes English, Hinglish, and Devanagari transcripts:
   - Maps Hindi number words (`ek`=1, `das`=10, `bees`=20, `tees`=30, `chalis`/`chaalis`=40, `pachas`=50, `saath`=60, `sattar`=70, `assi`=80, `nabbe`=90, `sau`=100, plus Devanagari digits `०-९`).
   - Extracts unit (`kilo`/`kg` = 1000g, `aadha` = 500g, `pav`/`paav` = 250g, `gram`/`gm` = custom `N` grams).
   - Extracts item name (known glossary: `tamatar`/`tomato`, `aloo`/`potato`, `pyaz`/`onion`, `paneer`, `seb`/`apple`, `kela`/`banana`, `chini`/`sugar`, `dal`, `chawal`/`rice`, or fallback unknown token).

### 2.3 Local Persistence (`lib/data/database_helper.dart`)
Single `sqflite` database (`sahitaul.db`, version 1) with 3 tables:
- `phone_profile`: `id INTEGER PRIMARY KEY`, `weight_grams REAL NOT NULL`, `device_label TEXT`, `language_code TEXT`, `updated_at INTEGER NOT NULL`
- `bills`: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `item_name TEXT NOT NULL`, `weight_grams REAL NOT NULL`, `rate_per_kg REAL NOT NULL`, `total_amount REAL NOT NULL`, `created_at INTEGER NOT NULL`
- `scale_checks`: `id INTEGER PRIMARY KEY AUTOINCREMENT`, `phone_weight REAL NOT NULL`, `step_size REAL NOT NULL`, `reading_a REAL NOT NULL`, `reading_g REAL NOT NULL`, `reading_t REAL NOT NULL`, `factor_k REAL NOT NULL`, `offset_b REAL NOT NULL`, `status TEXT NOT NULL`, `confirmed_twice INTEGER NOT NULL`, `estimated_overcharge REAL`, `created_at INTEGER NOT NULL`

### 2.4 Demo Scale Hardware (`demo-scale/`)
- **Components:** ESP32 DevKit + HX711 24-bit ADC + 5 kg Load Cell.
- **Modes (switchable via physical boot button or local softAP web toggle):**
  - `Mode 0 (Honest)`: Multiplier = `1.00`, Offset = `0 g`, rounded to `5 g` step.
  - `Mode 1 (Linear +10% Cheat)`: Multiplier = `1.10`, Offset = `0 g`, rounded to `5 g` step.
  - `Mode 2 (Threshold Cheat)`: `1.00` below `400 g`, `1.12` above `400 g` (demonstrates why `T - G` at heavy load catches smart rigged scales).
