# PRD.md — SahiTaul Product Requirements

## 1. Product Overview
SahiTaul helps daily shoppers in India verify two things at small counter scales (vegetables, fruits, grains, sweets, meat):
1. **Bill Check (Everyday Use):** Read the scale weight via camera + hear item & rate via voice -> calculate exact rupee amount.
2. **Scale Check (When in Doubt):** Use the user's own phone (calibrated once with its case) as a physical test weight across 3 readings (`A`, `G`, `T`) to detect percentage tampering (`k`) or fixed zero-offset tampering (`b`).

## 2. Core Mathematical Specifications (`lib/core/`)

### 2.1 Scale Check Variables
- `P`: Calibrated real weight of the user's phone with its current case (grams, e.g., `210.0`).
- `d`: Scale display step size / resolution (grams: `1`, `2`, `5`, `10`, or `20`; default `5`).
- `A`: Scale reading with **phone alone** (grams).
- `G`: Scale reading with **goods alone** (grams).
- `T`: Scale reading with **goods + phone together** (grams).
- `ratePerKg`: Item price per 1,000 g (₹).

### 2.2 Scale Check Formulas
```text
added_weight = T - G
k = (T - G) / P                  # Scale factor (1.00 = accurate)
b = A - (T - G)                  # Fixed zero offset in grams (0.0 = accurate)

# Guard against threshold-rigged scales (scales that read accurate <500g and cheat >500g):
# If |k - 1| > factor_limit, k is triggered at heavy load (G + P).
# Estimated real weight of goods:
if |k - 1| <= factor_limit:
    W = max(0, G - b)            # Pure offset error
else:
    W = max(0, (G - b) / k)      # Combined / linear gain error

overcharge_rupees = ((G - W) / 1000.0) * ratePerKg
```

### 2.3 Decision Rule (Simulation-Validated)
```text
factor_error = |k - 1.0|
factor_limit = d / P

fixed_error  = |b|
fixed_limit  = 1.5 * d

if (factor_error > 2.0 * factor_limit) OR (fixed_error > 2.0 * fixed_limit):
    status = RED        # "Scale looks wrong" (requires 2nd test confirmation before final lock)
elif (factor_error > factor_limit) OR (fixed_error > fixed_limit):
    status = YELLOW     # "Check again" (within 1x–2x rounding boundary)
else:
    status = GREEN      # "OK"
```
- **Large Step Warning:** If `d >= 20` or `(d / P) > 0.08`, display a clear notice: *"This scale's step size is too large for a phone-weight test."*

### 2.4 Bill Calculation Formula
```text
total_amount = (weight_grams / 1000.0) * rate_per_kg
```
- Supports unit conversions from voice/keypad:
  - `kg` / `kilo` -> `1000 g`
  - `500g` / `aadha kilo` -> `500 g`
  - `250g` / `pav` / `paav` -> `250 g`
  - `100g` -> `100 g`
  - If user says *"250 gram ka 30 rupaya"*, normalize to `ratePerKg = 30 * (1000 / 250) = ₹120/kg`.

## 3. Screen-by-Screen Requirements

1. **Setup Screen (First Launch & Settings)**
   - Input phone weight `P` in grams (with case/cover on) via keypad (valid range: `100 g – 400 g`).
   - Optional note (e.g., *"iQOO 16 + TPU case"*).
   - Select preferred language (`English`, `Hindi`, `Bilingual En/Hi`).
   - Reminder card: *"Re-calibrate if you change your phone cover."*

2. **Home Screen**
   - Shows saved phone weight badge (`Phone: 210 g`) + quick recalibrate button.
   - Two primary large action cards:
     - **Check Bill** (Daily weight × rate calculator)
     - **Check Scale** (3-step anti-tamper test)
   - Recent history preview + link to full **History Screen**.

3. **Check Bill Screen**
   - Live camera preview with a centered guide box for the 7-segment display + torch toggle.
   - Real-time stabilized weight pill (with confidence indicator + 1-tap edit keypad).
   - Push-to-talk / tap mic button for item & rate (e.g., *"Tamatar 40 rupaye kilo"*), plus quick-rate keypad.
   - Live calculated total (`₹`) + **Save Bill** button.

4. **Check Scale Screen (3-Step Guided Wizard)**
   - **Step 0 (Pre-check):** Select scale step `d` (`1g`, `2g`, `5g`, `10g`, `20g` — default `5g`) & hygiene reminder (*"Place phone in a clean bag or wipe pan; ensure scale shows 0"*).
   - **Step 1 (`A` — Phone Alone):** Place phone on scale -> enter/speak reading `A` (since screen faces up, voice or big keypad entry is primary).
   - **Step 2 (`G` — Goods Alone):** Remove phone, place goods -> scan with camera or type reading `G`.
   - **Step 3 (`T` — Both Together):** Place phone on top of bagged goods -> enter/speak reading `T`.
   - **Double-Check Loop:** If first run evaluates to `RED`, prompt user: *"Unusual reading detected. Please repeat once to confirm"* before showing final `RED` verdict.

5. **Result Screen**
   - Color-coded status banner:
     - 🟢 **OK** (`#16A34A`)
     - 🟡 **Check Again** (`#D97706`)
     - 🔴 **Scale Looks Wrong** (`#DC2626`)
   - Full transparent breakdown card: `P`, `A`, `G`, `T`, `k`, `b`, Estimated Real Weight `W`, and Overcharge (`₹`) if rate was provided.
   - Plain-language explanation (e.g., *"Adding your 210 g phone increased the reading by 230 g (+9.5%)."*).

6. **History Screen**
   - Tabs: **Bills** (with total spending summary) and **Scale Checks** (saved locally, private, never uploaded).
