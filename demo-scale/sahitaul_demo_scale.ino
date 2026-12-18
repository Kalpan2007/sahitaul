/*
 * SahiTaul Demo Scale Firmware
 * ============================
 * ESP32 DevKit + HX711 24-bit ADC + 5 kg Load Cell
 *
 * WIRING DIAGRAM
 * --------------
 *
 *   5 kg Load Cell            HX711               ESP32 DevKit
 *   --------------        ---------------        ---------------
 *   Red    (E+)  ------->  E+                          |
 *   Black  (E-)  ------->  E-                          |
 *   Green  (A+)  ------->  A+                          |
 *   White  (A-)  ------->  A-                          |
 *                           DOUT  -------------------> GPIO 16
 *                           SCK   -------------------> GPIO 4
 *                           VCC   --------------------> 3V3
 *                           GND   --------------------> GND
 *
 *   Boot button (GPIO 0, active-LOW, on-board)  -> short press / long press
 *   Built-in LED (GPIO 2)                       -> mode / calibration indicator
 *
 *   Notes:
 *     - Power HX711 from 3V3 (cleaner ADC reference than 5V VIN).
 *     - Load cell wires are per the common red/black/green/white convention;
 *       if readings are NEGATIVE, swap A+ and A- (green/white).
 *     - GPIO 0 must be HIGH at boot (it is; the button is only pressed by hand).
 *
 * MODES (ARCHITECTURE.md section 2.4)
 * -----------------------------------
 *   Mode 0  Honest            multiplier 1.00 (< 400 g) | 1.00 (>= 400 g)
 *   Mode 1  Linear +10%       multiplier 1.10 (all weights)
 *   Mode 2  Threshold Cheat   multiplier 1.00 (< 400 g) | 1.12 (>= 400 g)
 *   All modes: offset 0 g (tare), display rounded to nearest 5 g.
 *   Mode 2 shows why a light-check (T - G) passes a rigged scale but a
 *   heavy-load check (T - G at >= 400 g) catches it.
 *
 * CONTROLS
 * --------
 *   Short press  (< 500 ms)  : cycle mode 0 -> 1 -> 2 -> 0
 *   Long press   (>= 2000 ms): enter calibration routine
 *   LED: 1 blink = Mode 0, 2 blinks = Mode 1, 3 blinks = Mode 2,
 *        rapid blink = calibrating, fast triple flash = saved
 *
 * SERIAL COMMANDS (115200 baud, for app integration)
 * --------------------------------------------------
 *   GET_WEIGHT            -> "WEIGHT:1235"
 *   SET_MODE <0|1|2>      -> "OK: Mode set to N"
 *   MODE                  -> "MODE:N"
 *   TARE                  -> "OK: Tare complete"
 *   CALIBRATE <weight_g>  -> calibrate with the weight currently on the pan
 *   HELP                  -> command list
 *
 * WI-FI SOFTAP (optional, can be disabled with ENABLE_SOFTAP)
 * -----------------------------------------------------------
 *   SSID "SahiTaul-Demo" (open), web UI at http://192.168.4.1/
 *   Endpoints: GET /  GET /weight  GET /mode?set=N  POST|GET /calibrate?weight=N
 */

#include <HX711.h>
#include <Preferences.h>
#include <WiFi.h>
#include <WebServer.h>

// ============================================================
// BUILD OPTIONS
// ============================================================
#define ENABLE_SOFTAP 1          // 0 = skip Wi-Fi softAP entirely

// ============================================================
// HARDWARE PINS
// ============================================================
static const int PIN_HX711_DOUT  = 16;
static const int PIN_HX711_SCK   = 4;
static const int PIN_BUTTON      = 0;   // Boot button, active LOW
static const int PIN_LED         = 2;   // Built-in LED, active HIGH on most DevKits

// ============================================================
// MODE DEFINITIONS (ARCHITECTURE.md section 2.4)
// ============================================================
enum Mode : uint8_t {
  HONEST          = 0,
  LINEAR_CHEAT    = 1,
  THRESHOLD_CHEAT = 2,
  MODE_COUNT      = 3
};

static const float MODE_MULTIPLIER[MODE_COUNT]      = { 1.00f, 1.10f, 1.12f };
static const bool  MODE_USES_THRESHOLD[MODE_COUNT]  = { false, false, true };
static const char* MODE_NAME[MODE_COUNT]            = { "Honest", "Linear +10%", "Threshold 1.12@400g" };

static const float THRESHOLD_WEIGHT_G = 400.0f;   // Mode 2 threshold
static const float DISPLAY_STEP_G     = 5.0f;     // always round to nearest 5 g
static const unsigned long CALIBRATION_WEIGHT_DEFAULT_G = 1000UL;  // default known weight

// ============================================================
// TIMING CONSTANTS
// ============================================================
static const unsigned long READ_INTERVAL_MS      = 100;   // ~10 Hz main loop
static const uint8_t       HX711_SAMPLES_MAIN    = 5;     // averaged readings per main-loop weight
static const unsigned long DEBOUNCE_MS           = 50;
static const unsigned long SHORT_PRESS_MAX_MS    = 500;
static const unsigned long LONG_PRESS_MS         = 2000;
static const unsigned long BLINK_ON_MS           = 150;
static const unsigned long BLINK_OFF_MS          = 150;
static const unsigned long MODE_BLINK_GAP_MS     = 900;

// ============================================================
// GLOBALS
// ============================================================
HX711       scale;
Preferences prefs;
WebServer   server(80);

Mode    currentMode       = HONEST;
float   calibrationFactor = 0.0f;   // HX711 scale factor (units -> grams), NVS-backed
float   zeroOffset        = 0.0f;   // tare offset in raw counts, NVS-backed
bool    calibrating       = false;  // suspends the mode-cycle button handler

// --- button state machine (non-blocking) ---
bool          btnWasPressed   = false;
unsigned long btnPressStartMs = 0;
bool          btnLongHandled  = false;

// --- serial line assembly (non-blocking) ---
String serialLine = "";

// --- one-shot serial flags requested during runCalibration() ---
volatile bool     calWeightRequested = false;
volatile float    calRequestedWeight = 0.0f;
volatile bool     calTareRequested   = false;

// ============================================================
// FORWARD DECLARATIONS
// ============================================================
void   loadCalibration();
void   saveCalibration();
bool   calibrateWithWeight(float knownGrams);
void   tareScale(bool persist);
void   runCalibration();
float  readWeightRaw(uint8_t samples);
float  applyMode(float weight);
float  roundToStep(float weight, float step);
int    displayedWeightForOutput(float weight);
void   setMode(Mode newMode);
void   cycleMode();
void   indicateMode(Mode mode);
void   indicateCalibrationActive();
void   indicateSaved();
void   handleButton();
void   pollSerial();
void   executeSerialCommand(const String& line);
#if ENABLE_SOFTAP
void   startSoftAP();
void   handleWebRoot();
void   handleWebMode();
void   handleWebWeight();
void   handleWebCalibrate();
#endif

// ============================================================
// SETUP
// ============================================================
void setup() {
  Serial.begin(115200);
  delay(200);                       // let the USB-CDC attach

  Serial.println();
  Serial.println(F("=============================================="));
  Serial.println(F("  SahiTaul Demo Scale  |  ESP32 + HX711 5 kg"));
  Serial.println(F("=============================================="));

  pinMode(PIN_BUTTON, INPUT_PULLUP);
  pinMode(PIN_LED, OUTPUT);
  digitalWrite(PIN_LED, LOW);

  scale.begin(PIN_HX711_DOUT, PIN_HX711_SCK);
  if (!scale.wait_ready_timeout(2000)) {
    Serial.println(F("[WARN] HX711 not responding within 2 s."));
    Serial.println(F("       Check wiring: DOUT=GPIO16, SCK=GPIO4, VCC=3V3, GND."));
  } else {
    Serial.println(F("[OK] HX711 detected."));
  }

  prefs.begin("sahitaul", false);

  loadCalibration();
  if (calibrationFactor == 0.0f || zeroOffset == 0.0f) {
    Serial.println(F("[CAL] No valid calibration in NVS. Starting calibration."));
    runCalibration();
  } else {
    scale.set_scale(calibrationFactor);
    scale.set_offset(zeroOffset);
    Serial.print(F("[CAL] Loaded factor="));   Serial.print(calibrationFactor, 6);
    Serial.print(F("  offset="));               Serial.println(zeroOffset, 2);
  }

  uint8_t savedMode = prefs.getUChar("mode", HONEST);
  if (savedMode < MODE_COUNT) currentMode = (Mode)savedMode;
  Serial.print(F("[MODE] Startup mode: "));
  Serial.print(currentMode);
  Serial.print(F(" ("));
  Serial.print(MODE_NAME[currentMode]);
  Serial.println(F(")"));
  indicateMode(currentMode);

#if ENABLE_SOFTAP
  startSoftAP();
#endif

  Serial.println(F("[READY] Serial commands: GET_WEIGHT | SET_MODE <0|1|2> | MODE | TARE | CALIBRATE <g> | HELP"));
  Serial.println();
}

// ============================================================
// MAIN LOOP  (~10 Hz)
// ============================================================
void loop() {
  handleButton();
  pollSerial();

#if ENABLE_SOFTAP
  server.handleClient();
#endif

  static unsigned long lastRead = 0;
  unsigned long now = millis();
  if (now - lastRead >= READ_INTERVAL_MS) {
    lastRead = now;

    float raw       = readWeightRaw(HX711_SAMPLES_MAIN);   // true grams
    float displayed = roundToStep(applyMode(raw), DISPLAY_STEP_G);

    Serial.print(F("Weight: "));
    Serial.print(displayed, 0);
    Serial.print(F(" g   (mode "));
    Serial.print(currentMode);
    Serial.print(F(": "));
    Serial.print(MODE_NAME[currentMode]);
    Serial.print(F(", raw "));
    Serial.print(raw, 1);
    Serial.println(F(" g)"));
  }

  delay(5);   // small yield; keep total loop cadence near 10 Hz
}

// ============================================================
// WEIGHT MATH
// ============================================================
// True weight in grams from the HX711 (average of N samples).
float readWeightRaw(uint8_t samples) {
  if (!scale.is_ready()) {
    // HX711 max conversion rate is 10 Hz (RATE pin LOW) or 80 Hz (HIGH);
    // wait briefly for the next conversion rather than returning garbage.
    unsigned long start = millis();
    while (!scale.is_ready() && (millis() - start) < 200) {
      delay(1);
    }
    if (!scale.is_ready()) return 0.0f;
  }
  return scale.get_units(samples);
}

// Apply the active mode's cheat function.
float applyMode(float weight) {
  // Negative readings (platform removed / drift) stay honest in every mode.
  if (weight <= 0.0f) return weight;

  if (MODE_USES_THRESHOLD[currentMode] && weight >= THRESHOLD_WEIGHT_G) {
    return weight * 1.12f;
  }
  return weight * MODE_MULTIPLIER[currentMode];
}

// Round to the nearest multiple of step (5 g for display).
float roundToStep(float weight, float step) {
  if (step <= 0.0f) return weight;
  return roundf(weight / step) * step;
}

// Integer grams for serial/JSON output (e.g. 1234.6 -> 1235).
int displayedWeightForOutput(float weight) {
  return (int)lroundf(weight);
}

// ============================================================
// MODE MANAGEMENT
// ============================================================
void setMode(Mode newMode) {
  if (newMode >= MODE_COUNT) return;
  currentMode = newMode;
  prefs.putUChar("mode", (uint8_t)currentMode);
  Serial.print(F("[MODE] Set to "));
  Serial.print(currentMode);
  Serial.print(F(" ("));
  Serial.print(MODE_NAME[currentMode]);
  Serial.println(F(")"));
  indicateMode(currentMode);
}

void cycleMode() {
  Mode next = (Mode)((currentMode + 1) % MODE_COUNT);
  setMode(next);
}

// ============================================================
// LED INDICATION (blocking; used outside the hot path)
// ============================================================
void ledWrite(bool on) {
  digitalWrite(PIN_LED, on ? HIGH : LOW);
}

void blink(int times, unsigned long onMs, unsigned long offMs) {
  for (int i = 0; i < times; i++) {
    ledWrite(true);
    delay(onMs);
    ledWrite(false);
    if (i < times - 1) delay(offMs);
  }
}

// 1 blink = Mode 0, 2 = Mode 1, 3 = Mode 2, then a pause.
void indicateMode(Mode mode) {
  blink(mode + 1, BLINK_ON_MS, BLINK_OFF_MS);
  delay(MODE_BLINK_GAP_MS);
}

void indicateCalibrationActive() {
  blink(6, 60, 60);
}

void indicateSaved() {
  blink(3, 60, 60);
}

// ============================================================
// BUTTON HANDLING (non-blocking, skipped while calibrating)
// ============================================================
void handleButton() {
  if (calibrating) return;             // runCalibration() owns the button

  bool pressed = (digitalRead(PIN_BUTTON) == LOW);

  if (pressed && !btnWasPressed) {
    btnWasPressed   = true;
    btnPressStartMs = millis();
    btnLongHandled  = false;
  }
  else if (pressed && btnWasPressed && !btnLongHandled) {
    if (millis() - btnPressStartMs >= LONG_PRESS_MS) {
      btnLongHandled = true;           // fires once per hold
      Serial.println(F("[BTN] Long press -> calibration"));
      runCalibration();
    }
  }
  else if (!pressed && btnWasPressed) {
    unsigned long held = millis() - btnPressStartMs;
    btnWasPressed  = false;
    if (!btnLongHandled && held >= DEBOUNCE_MS && held <= SHORT_PRESS_MAX_MS) {
      Serial.println(F("[BTN] Short press -> next mode"));
      cycleMode();
    }
  }
}

// ============================================================
// SERIAL PROTOCOL
// ============================================================
// Non-blocking line assembly so the 10 Hz loop is never stalled
// waiting on the serial port.
void pollSerial() {
  while (Serial.available() > 0) {
    char c = (char)Serial.read();
    if (c == '\r') continue;
    if (c == '\n') {
      if (serialLine.length() > 0) {
        executeSerialCommand(serialLine);
        serialLine = "";
      }
    } else if (serialLine.length() < 64) {
      serialLine += c;
    }
  }
}

void executeSerialCommand(const String& rawLine) {
  String line = rawLine;
  line.trim();
  if (line.length() == 0) return;

  String upper = line;
  upper.toUpperCase();

  if (upper.startsWith("GET_WEIGHT")) {
    float raw       = readWeightRaw(HX711_SAMPLES_MAIN);
    float displayed = roundToStep(applyMode(raw), DISPLAY_STEP_G);
    Serial.print(F("WEIGHT:"));
    Serial.println(displayedWeightForOutput(displayed));
  }
  else if (upper.startsWith("SET_MODE")) {
    int m = line.substring(8).toInt();
    if (m >= 0 && m < (int)MODE_COUNT) {
      setMode((Mode)m);
      Serial.print(F("OK: Mode set to "));
      Serial.println(m);
    } else {
      Serial.println(F("ERROR: Invalid mode. Use 0, 1 or 2."));
    }
  }
  else if (upper == "MODE") {
    Serial.print(F("MODE:"));
    Serial.println(currentMode);
  }
  else if (upper == "TARE") {
    if (calibrating) {
      // Act as the step-1 confirmation of runCalibration().
      calTareRequested = true;
      Serial.println(F("OK: Tare signal sent to calibration."));
    } else {
      tareScale(true);
      Serial.println(F("OK: Tare complete"));
    }
  }
  else if (upper.startsWith("CALIBRATE")) {
    float w = line.substring(9).toFloat();
    if (w > 0.0f) {
      if (calibrating) {
        // Called while runCalibration() is waiting for the known weight:
        // hand the requested weight to that routine instead of racing it.
        calRequestedWeight = w;
        calWeightRequested = true;
        Serial.print(F("OK: Using "));
        Serial.print(w, 1);
        Serial.println(F(" g as the calibration weight."));
      } else {
        Serial.print(F("[CAL] Assume "));
        Serial.print(w, 1);
        Serial.print(F(" g is on the pan. Calibrating..."));
        if (calibrateWithWeight(w)) {
          Serial.println(F("OK: Calibration saved."));
        } else {
          Serial.println(F("ERROR: Reading <= 0 g. Place the weight on the pan and retry."));
        }
      }
    } else {
      Serial.println(F("Usage: CALIBRATE <known_weight_grams>"));
    }
  }
  else if (upper == "HELP") {
    Serial.println(F("Commands:"));
    Serial.println(F("  GET_WEIGHT           - return WEIGHT:<grams>"));
    Serial.println(F("  SET_MODE <0|1|2>     - 0=Honest 1=Linear+10% 2=Threshold"));
    Serial.println(F("  MODE                 - return MODE:<n>"));
    Serial.println(F("  TARE                 - zero the scale and persist"));
    Serial.println(F("  CALIBRATE <g>        - calibrate with known weight on pan"));
    Serial.println(F("  HELP                 - this list"));
  }
  else {
    Serial.print(F("Unknown command: "));
    Serial.println(line);
    Serial.println(F("Type HELP for the command list."));
  }
}

// ============================================================
// PERSISTENCE (NVS via Preferences)
// ============================================================
void loadCalibration() {
  calibrationFactor = prefs.getFloat("cal_factor", 0.0f);
  zeroOffset        = prefs.getFloat("zero_offset", 0.0f);
}

void saveCalibration() {
  prefs.putFloat("cal_factor", calibrationFactor);
  prefs.putFloat("zero_offset", zeroOffset);
  prefs.putUChar("mode", (uint8_t)currentMode);
  Serial.println(F("[NVS] Calibration + mode saved."));
}

// Recalibrate the scale factor assuming `knownGrams` is on the pan.
// The HX711 library's get_units() returns get_raw_average() / scale.get_scale(),
// so with the current factor the reading is in grams; solving
//   knownGrams = rawAvg / oldFactor        (rawAvg measured with factor=1 below)
// we take raw counts directly:
//   newFactor   = rawAvg / knownGrams
// Returns true on success.
bool calibrateWithWeight(float knownGrams) {
  if (knownGrams <= 0.0f) return false;

  if (!scale.is_ready()) {
    unsigned long start = millis();
    while (!scale.is_ready() && (millis() - start) < 500) delay(1);
    if (!scale.is_ready()) return false;
  }

  // Sample raw counts with factor forced to 1 so the math is unambiguous.
  float oldFactor = scale.get_scale();
  scale.set_scale(1.0f);
  float rawCounts = scale.get_units(20);   // raw average counts above offset
  if (rawCounts <= 0.0f) {
    scale.set_scale(oldFactor);            // restore, nothing changed
    return false;
  }

  calibrationFactor = rawCounts / knownGrams;
  scale.set_scale(calibrationFactor);
  scale.set_offset(zeroOffset);
  saveCalibration();

  Serial.print(F("[CAL] factor="));
  Serial.print(calibrationFactor, 6);
  Serial.print(F("  (known="));
  Serial.print(knownGrams, 1);
  Serial.print(F(" g, raw="));
  Serial.print(rawCounts, 2);
  Serial.println(F(")"));
  indicateSaved();
  return true;
}

void tareScale(bool persist) {
  Serial.println(F("[TARE] Reading zero offset (20 samples)..."));
  scale.tare(20);
  zeroOffset = scale.get_offset();
  if (persist) saveCalibration();
  Serial.print(F("[TARE] Done. offset="));
  Serial.println(zeroOffset, 2);
}

// ============================================================
// CALIBRATION ROUTINE
// ============================================================
// Two-step guided calibration:
//   Step 1: empty pan  -> press button (or send TARE)  -> auto tare
//   Step 2: place known weight -> press button (or send CALIBRATE <g>)
//           -> compute + save scale factor to NVS
// Owns the button while running (calibrating == true suspends mode cycling).
void runCalibration() {
  calibrating = true;

  Serial.println();
  Serial.println(F("=============================================="));
  Serial.println(F("  CALIBRATION"));
  Serial.println(F("=============================================="));

  indicateCalibrationActive();

  // Sanity: make sure the ADC is alive before guiding the user.
  if (!scale.wait_ready_timeout(3000)) {
    Serial.println(F("ERROR: HX711 not responding. Aborting calibration."));
    calibrating = false;
    return;
  }

  // ---------- Step 1: tare ----------
  Serial.println();
  Serial.println(F("STEP 1/2: Remove ALL weight from the pan."));
  Serial.println(F("  Short-press the button (or send TARE) when ready."));
  waitForButtonOrSerialTare();
  tareScale(false);

  // ---------- Step 2: known weight ----------
  Serial.println();
  Serial.println(F("STEP 2/2: Place a known weight on the pan."));
  Serial.print  (F("  Default = "));
  Serial.print(CALIBRATION_WEIGHT_DEFAULT_G);
  Serial.println(F(" g. Override by sending: CALIBRATE <grams>"));
  Serial.println(F("  Short-press the button when the reading is stable."));

  float knownWeight = CALIBRATION_WEIGHT_DEFAULT_G;
  bool  gotWeight   = false;
  waitForButtonOrSerialWeight(knownWeight, gotWeight);

  if (!gotWeight) {
    Serial.println(F("  No override received; using the default weight."));
  }

  Serial.print(F("  Using known weight: "));
  Serial.print(knownWeight, 1);
  Serial.println(F(" g"));

  // Compute + save the scale factor in one shot.
  if (!calibrateWithWeight(knownWeight)) {
    Serial.println(F("ERROR: Invalid reading. Calibration aborted (previous values kept)."));
    calibrating = false;
    return;
  }

  // Show the verification reading.
  float check = readWeightRaw(10);
  Serial.print(F("  Verification reading: "));
  Serial.print(check, 1);
  Serial.println(F(" g (should match the known weight)"));

  Serial.println(F("CALIBRATION COMPLETE."));
  Serial.println(F("=============================================="));
  Serial.println();

  indicateMode(currentMode);
  calibrating = false;
}

// Block until a short button press (or a TARE command) arrives.
void waitForButtonOrSerialTare() {
  while (true) {
    pollSerial();
    if (calTareRequested) {
      calTareRequested = false;     // one-shot confirmation for step 1
      return;
    }
#if ENABLE_SOFTAP
    server.handleClient();
#endif
    if (waitForButtonPressEdge()) return;
    delay(5);
  }
}

// Block until a short button press (or CALIBRATE <g> command) arrives.
void waitForButtonOrSerialWeight(float& knownWeight, bool& gotWeight) {
  unsigned long start = millis();
  while (true) {
    pollSerial();
#if ENABLE_SOFTAP
    server.handleClient();
#endif
    if (calWeightRequested) {
      calWeightRequested = false;
      if (calRequestedWeight > 0.0f) {
        knownWeight = calRequestedWeight;
        gotWeight   = true;
      }
      return;
    }
    if (waitForButtonPressEdge()) return;
    if (millis() - start > 120000UL) {  // 2 min timeout -> keep default
      Serial.println(F("  Timeout; using default calibration weight."));
      return;
    }
    delay(5);
  }
}

// True exactly once per press+release cycle (debounced, non-blocking body).
bool waitForButtonPressEdge() {
  static bool wasPressed = false;
  static unsigned long pressStart = 0;
  static unsigned long lastChange = 0;

  bool pressed = (digitalRead(PIN_BUTTON) == LOW);
  unsigned long now = millis();

  if (pressed != wasPressed && (now - lastChange) >= DEBOUNCE_MS) {
    lastChange = now;
    if (pressed) {
      pressStart = now;
      wasPressed = true;
    } else {
      wasPressed = false;
      unsigned long held = now - pressStart;
      // Treat a hold as "confirm" only if it was a short press; a long
      // press during calibration is ignored so we never re-enter here.
      if (held >= DEBOUNCE_MS && held <= SHORT_PRESS_MAX_MS) {
        return true;
      }
    }
  }
  return false;
}

// ============================================================
// WI-FI SOFTAP + TINY WEB UI (optional)
// ============================================================
#if ENABLE_SOFTAP
static const char* AP_SSID = "SahiTaul-Demo";
static const char* AP_PASS = "";          // open network

void startSoftAP() {
  WiFi.mode(WIFI_AP);
  WiFi.softAP(AP_SSID, AP_PASS);

  IPAddress ip = WiFi.softAPIP();
  Serial.print(F("[AP ] SSID: "));   Serial.println(AP_SSID);
  Serial.print(F("[AP ] URL : http://"));  Serial.println(ip);

  server.on("/", handleWebRoot);
  server.on("/weight", handleWebWeight);
  server.on("/mode", handleWebMode);
  server.on("/calibrate", handleWebCalibrate);
  server.begin();
  Serial.println(F("[AP ] HTTP server started."));
}

void handleWebRoot() {
  // ESP32: PROGMEM is a no-op, so the plain char[] binds to the
  // send(code, content_type, const char*) overload with zero heap copy.
  server.send(200, "text/html", kIndexHtml);
}

void handleWebWeight() {
  float raw       = readWeightRaw(HX711_SAMPLES_MAIN);
  float displayed = roundToStep(applyMode(raw), DISPLAY_STEP_G);
  String json = "{\"weight\":" + String(displayedWeightForOutput(displayed)) +
                ",\"raw\":" + String(raw, 1) +
                ",\"mode\":" + String(currentMode) + "}";
  server.send(200, "application/json", json);
}

void handleWebMode() {
  if (server.hasArg("set")) {
    int m = server.arg("set").toInt();
    if (m >= 0 && m < (int)MODE_COUNT) {
      setMode((Mode)m);
      server.send(200, "application/json",
                  "{\"success\":true,\"mode\":" + String(m) + "}");
      return;
    }
    server.send(400, "application/json", "{\"success\":false,\"error\":\"invalid mode\"}");
    return;
  }
  server.send(200, "application/json", "{\"mode\":" + String(currentMode) + "}");
}

void handleWebCalibrate() {
  if (!server.hasArg("weight")) {
    server.send(400, "application/json", "{\"success\":false,\"error\":\"missing weight\"}");
    return;
  }
  float w = server.arg("weight").toFloat();
  if (w <= 0.0f) {
    server.send(400, "application/json", "{\"success\":false,\"error\":\"invalid weight\"}");
    return;
  }
  if (calibrating) {
    calRequestedWeight = w;
    calWeightRequested = true;
    server.send(202, "application/json", "{\"success\":true,\"pending\":true}");
    return;
  }
  // Calibrate assuming `w` grams is on the pan (handles raw-counts math + NVS save).
  if (!calibrateWithWeight(w)) {
    server.send(500, "application/json", "{\"success\":false,\"error\":\"bad reading or weight\"}");
    return;
  }
  server.send(200, "application/json",
              "{\"success\":true,\"factor\":" + String(calibrationFactor, 6) + "}");
}

// Small single-file UI, kept as a raw literal to avoid heap churn.
static const char kIndexHtml[] PROGMEM = R"rawliteral(
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>SahiTaul Demo Scale</title>
<style>
  body{font-family:system-ui,sans-serif;max-width:420px;margin:0 auto;padding:16px;background:#0f172a;color:#e2e8f0}
  h1{font-size:20px;text-align:center}
  .weight{font-size:56px;font-weight:700;text-align:center;font-variant-numeric:tabular-nums;color:#34d399;margin:8px 0 20px}
  .raw{text-align:center;color:#64748b;font-size:12px;margin-bottom:20px}
  .btns{display:flex;gap:8px}
  .btns button{flex:1;padding:14px 0;border:0;border-radius:10px;font-size:14px;font-weight:600;cursor:pointer;color:#fff;opacity:.45}
  .btns button.active{opacity:1;outline:3px solid #38bdf8}
  #b0{background:#10b981}#b1{background:#f59e0b}#b2{background:#ef4444}
  .cal{margin-top:14px;width:100%;padding:12px;border:0;border-radius:10px;background:#334155;color:#e2e8f0;font-size:14px;cursor:pointer}
  .status{margin-top:14px;text-align:center;font-size:12px;color:#94a3b8;min-height:16px}
</style>
</head>
<body>
<h1>SahiTaul Demo Scale</h1>
<div class="weight" id="w">-- g</div>
<div class="raw" id="r">raw: -- g</div>
<div class="btns">
  <button id="b0" onclick="setMode(0)">Honest</button>
  <button id="b1" onclick="setMode(1)">Linear +10%</button>
  <button id="b2" onclick="setMode(2)">Threshold</button>
</div>
<button class="cal" onclick="calibrate()">Calibrate with 1000 g</button>
<div class="status" id="s">connecting...</div>
<script>
const w=document.getElementById('w'),r=document.getElementById('r'),s=document.getElementById('s'),
      bs=[0,1,2].map(i=>document.getElementById('b'+i));
const names=['Honest','Linear +10%','Threshold 1.12@400g'];
function ui(mode){bs.forEach((b,i)=>b.classList.toggle('active',i===mode));}
async function poll(){
  try{
    const d=await(await fetch('/weight')).json();
    w.textContent=d.weight+' g';
    r.textContent='raw: '+d.raw+' g  |  '+names[d.mode];
    ui(d.mode);
    s.textContent='ok '+new Date().toLocaleTimeString();
  }catch(e){s.textContent='error: '+e.message;}
}
async function setMode(m){
  try{await fetch('/mode?set='+m);poll();}catch(e){s.textContent='error: '+e.message;}
}
async function calibrate(){
  s.textContent='calibrating... put 1000 g on pan';
  try{await fetch('/calibrate?weight=1000');s.textContent='calibration saved';poll();}
  catch(e){s.textContent='error: '+e.message;}
}
poll();setInterval(poll,2000);
</script>
</body>
</html>
)rawliteral";
#endif  // ENABLE_SOFTAP
