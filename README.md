<div align="center">

<img src="cover.jpg" alt="SahiTaul showing that a shop scale looks wrong" width="100%">

# SahiTaul · सही तौल

### Your phone checks the shop's weighing scale and your bill.

**iQOO Builders Cup – India Edition** · **FinTech and Commerce** · **Team Garuda**

</div>

---

> **You pay for 1.1 kg. You get 1 kg. How would you know?**
>
> SahiTaul uses the one test weight people already carry: the phone in their pocket.

## At a glance

| | |
|---|---|
| **Problem** | Customers cannot easily check if a shop's scale or bill is right |
| **Solution** | Scan the scale, say the rate and check the bill. In doubt, use your phone as a test weight. |
| **Why a phone** | It is the camera, the voice input, the AI and the test weight, all in one |
| **First users** | Daily shoppers at small shop counters |
| **Extra hardware** | None |
| **Stage** | Concept and design. The scale-check rule has been tested in simulation. The app is the next step. |

## Contents

- [The problem](#the-problem)
- [The solution](#the-solution)
- [The idea behind the scale check](#the-idea-behind-the-scale-check)
- [Simulation results](#simulation-results)
- [Why this has to be a phone app](#why-this-has-to-be-a-phone-app)
- [What is new](#what-is-new)
- [Architecture](#architecture)
- [How each part works](#how-each-part-works)
- [Tech stack](#tech-stack)
- [Live demo](#live-demo)
- [Build plan](#build-plan)
- [Impact and business model](#impact-and-business-model)
- [Limits and how we handle them](#limits-and-how-we-handle-them)
- [Privacy and fairness](#privacy-and-fairness)
- [Team](#team)
- [Sources](#sources)

---

## The problem

Vegetables, fruit, grains, sweets and meat are often sold loose in India. The customer sees a number on a scale, hears a price and pays. Both the **weight** and the **bill** are taken on trust.

That trust has been broken in real cases:

| Where | What was reported |
|---|---|
| **Bengaluru** | Police arrested 17 shopkeepers over chips fitted in weighing machines. They included ration shops, scrap shops and meat stalls. [[1]](#sources) |
| **Jhabua, Madhya Pradesh** | A grain merchant was arrested, accused of using a remote to cut 5 kg from each bag of a farmer's wheat. [[2]](#sources) |
| **Greater Noida** | Four people were arrested, accused of rigging weighbridges with chips and remotes. Police linked the fraud to six states. [[3]](#sources) |

Honest shopkeepers lose as well, because they have no simple way to prove that their scale is right.

## The solution

### 1. Check the bill, every day

1. Point the camera at the scale. The app reads the weight.
2. Say the item and rate: *"Tomato 40 rupees kilo."*
3. See the correct bill and save it.

### 2. Check the scale, when in doubt

1. Weigh the **phone alone**.
2. Weigh the **goods alone**.
3. Weigh **both together**.

SahiTaul compares the three readings with the phone's real weight:

| Result | Meaning |
|---|---|
| 🟢 **OK** | The readings match the phone's real weight |
| 🟡 **Check again** | There is a small difference, so repeat the test |
| 🔴 **Scale looks wrong** | The difference is too big to be normal rounding |

The app shows the numbers and what they cost you. It does not accuse the shop.

## The idea behind the scale check

A phone weighs the same in every shop. If a scale is correct, adding the phone must add exactly the phone's weight.

| Symbol | Meaning |
|---|---|
| `P` | Real weight of the phone, saved during setup |
| `A` | Reading with the phone alone |
| `G` | Reading with the goods alone |
| `T` | Reading with both together |

```text
Scale factor    k = (T - G) / P        1.00 on a correct scale
Fixed error     b = A - (T - G)        0 g on a correct scale
Real weight     W = (G - b) / k
Overcharge        = (G - W) × rate per gram
```

### Worked example

Phone: 210 g. Tomatoes: really 1,000 g. Rate: ₹40 per kg. Scale step: 5 g.

| Scale | `A` | `G` | `T` | `k` | `b` | Result | Overcharge |
|---|---|---|---|---|---|---|---|
| Correct | 210 | 1,000 | 1,210 | 1.00 | 0 | 🟢 OK | ₹0 |
| Shows 10% extra | 230 | 1,100 | 1,330 | 1.10 | 0 | 🔴 Looks wrong | about ₹4 |
| Always adds 100 g | 310 | 1,100 | 1,310 | 1.00 | 100 | 🔴 Looks wrong | ₹4 |

### Why three readings?

A scale that always adds 100 g passes the "phone on top" test, because both readings carry the same extra 100 g. Weighing the phone alone catches it. Together, the three readings cover both kinds of error.

### The decision rule

Every scale rounds its display to a step `d`, such as 5 g. Our limits come from that rounding:

```text
factor_error = |k - 1|      factor_limit = d / P
fixed_error  = |b|          fixed_limit  = 1.5 × d

RED     if either error is more than twice its limit
YELLOW  if either error is above its limit
GREEN   otherwise
```

In the app, a red result must repeat in a second test before it is shown as final.

## Simulation results

We tested this rule on a computer before building the app. Each row is 100,000 random weighings, with phones of 180–230 g and goods of 250 g–3 kg. These are results from a **single test**, without the second check.

**On scales with a 5 g step:**

| Scale | 🟢 OK | 🟡 Check again | 🔴 Looks wrong |
|---|---|---|---|
| Correct | **100%** | 0% | **0%** |
| 5% extra | 0.4% | 45.4% | 54.2% |
| 10% extra | 0% | 0% | **100%** |
| Always adds 50 g | 0% | 0% | **100%** |

**On scales with a 10 g step:**

| Scale | 🟢 OK | 🟡 Check again | 🔴 Looks wrong |
|---|---|---|---|
| Correct | **100%** | 0% | **0%** |
| 10% extra | 0.5% | 45.6% | 53.9% |
| 20% extra | 0% | 0% | **100%** |
| Always adds 50 g | 0% | 0% | **100%** |

**What this shows:** the rule never blamed a correct scale, and it caught every scale that was 10% wrong on a 5 g step.

The simulation covers display rounding only. Tests on real shop scales come next.

## Why this has to be a phone app

| Phone feature | Its job in SahiTaul |
|---|---|
| **The phone's own weight** | The test weight |
| **Camera** | Films the scale's display |
| **On-device AI** | Reads the digits from live video |
| **Microphone** | Takes the item and rate by voice |
| **Local storage** | Keeps bills and checks on the phone |

A website or a laptop cannot replace this. The phone is part of the measurement itself.

While the phone is sitting on the scale, the user says or types the reading.

## What is new

| What exists today | What SahiTaul does differently |
|---|---|
| Apps that claim to turn a phone into a scale | Tests the shop's scale instead of replacing it |
| Apps that guess weight from a photo | Uses a known weight and simple maths |
| The known tip of weighing your phone at a shop [[4]](#sources) | Separates two kinds of error, allows for rounding and shows the cost in rupees |
| Calculator and expense apps | Takes the weight from the camera and the rate from voice |

Using a phone as a known weight is not our invention. Turning it into a complete, guided check for daily shopping is our work. We searched for an app that already does this and did not find one.

## Architecture

```mermaid
flowchart LR
    subgraph Input
        CAM[Camera]
        MIC[Microphone]
        KEY[Keypad]
    end
    subgraph AI[On-device AI]
        READ[Digit reader]
        VOICE[Speech to item and rate]
    end
    subgraph Core[Plain maths]
        BILL[Bill check]
        SCALE[Scale check]
    end
    CAM --> READ
    MIC --> VOICE
    READ --> OK[User confirms]
    VOICE --> OK
    KEY --> OK
    OK --> BILL
    OK --> SCALE
    P[Saved phone weight] --> SCALE
    BILL --> OUT[Result screen]
    SCALE --> OUT
    OUT --> DB[(Phone storage)]
```

**AI reads the numbers. Simple maths makes the decision.** The same readings always give the same result, and the user can see every step.

## How each part works

### Reading the scale

Many shop scales use glowing seven-segment digits that flicker and reflect light. Our approach:

1. The user places the display inside a guide box.
2. The app crops, straightens and cleans the image.
3. A small on-device model reads each digit and the decimal point.
4. Several video frames vote on the final number.
5. If the frames disagree, the app asks the user to type it.

### Understanding the rate

| User says | App understands |
|---|---|
| "Tomato 40 rupees kilo" | Tomato, ₹40 per kg |
| "Aloo tees rupaye kilo" | Potato, ₹30 per kg |
| "Paneer 90 rupees pav" | Paneer, ₹90 per 250 g |

We start with Hindi and English, with a keypad for noisy places or when voice is not available offline.

### Setting the phone's weight

The weight on a spec sheet leaves out the case. The user weighs the phone once, with its case, on a scale they trust. A new case needs a new setup.

## Tech stack

| Part | Choice | Why |
|---|---|---|
| App | Flutter, Dart | Our whole team knows it, so we build and fix faster |
| Camera | [`camera`](https://pub.dev/packages/camera) | Sends live video frames to the app |
| Image clean-up | [`opencv_dart`](https://pub.dev/packages/opencv_dart) | Cropping, straightening, contrast |
| Digit reading | Small model on [`flutter_litert`](https://pub.dev/packages/flutter_litert) | Runs on the phone, away from the main screen thread |
| Voice | [`speech_to_text`](https://pub.dev/packages/speech_to_text) | Short phrases through the phone's own speech recognition |
| Storage | [`sqflite`](https://pub.dev/packages/sqflite) | Saves bills and checks on the phone |
| Demo scale | Load cell, HX711, ESP32 | A scale we can rig on purpose |

## Live demo

One correct scale. One scale rigged to show 10% extra. Some tomatoes.

1. SahiTaul reads the weight, hears the rate and shows the bill.
2. A judge weighs **their own phone** on the correct scale.
3. The same phone goes on the rigged scale, alone and then with the tomatoes.
4. SahiTaul shows **"Scale looks wrong"** and the extra cost in rupees.

The judge uses their own phone and can check the maths by hand.

## Build plan

| Stage | What we build | Done when |
|---|---|---|
| **1. Core** | Bill maths, scale check, keypad | Both checks work with typed numbers |
| **2. Camera** | Digit reading from live video | The app reads a real scale |
| **3. Voice** | Item and rate in Hindi and English | A bill is checked without typing |
| **4. Real tests** | Rigged demo scale and visits to local shops | We have results from real scales |
| **5. Polish** | Speed, battery use and design | The full demo works three times in a row |

### Our goals for real-world tests

| Test | Goal |
|---|---|
| Correct scale shown as red | Never |
| 10% rigged scale with a 5 g step | Caught at least 95% of the time |
| Confirmed digit readings | At least 95% correct |
| Time for a bill check | Under 10 seconds |

These are goals. We will publish the real results here, good or bad.

## Impact and business model

**For a family:** on a scale that shows 10% extra, one kilo of ₹40 tomatoes costs about ₹4 more. Every day for a year, that is **₹1,460**.

**For honest shops:** a simple way to show customers that their scale is right.

| Who | What they get | Model |
|---|---|---|
| Shoppers | Bill check, scale check, spending history | Free |
| Shops | "Sahi Taul" trust badge with regular checks | Subscription |
| Markets and store chains | Dashboard of scale checks | Yearly plan |

This is our starting plan. We will test it with shopkeepers before setting prices.

## Limits and how we handle them

| Limit | How we handle it |
|---|---|
| Very small errors hide inside the scale's rounding | Show the limit for each scale and never claim more |
| Big scales with steps of 20 g or more need a heavier test weight | Start with small counter scales |
| A hidden remote could be switched off during a test | Tell users that a pass is a good sign, not proof |
| Some displays are hard to read | Several frames, then the keypad |
| Phone hygiene | Remind the user to use a clean bag and reset the scale to zero |

## Privacy and fairness

- Bills and checks stay on the phone.
- Video is used only to read the number and is not saved.
- The main features need no login.
- No shop is named in public because of one test.
- SahiTaul is a guide for customers. It does not replace official inspection.

## Team

### Team Garuda

| Member |
|---|
| **Kalpan Kaneriya** |
| **Dax Patel** |
| **Kalp Patel** |

## Sources

1. Deccan Herald: [Weighing scale racket in Bengaluru busted by Kamakshipalya police](https://www.deccanherald.com/india/karnataka/bengaluru/weighing-scale-racket-in-bengaluru-busted-by-kamakshipalya-police-1201713.html)
2. PTI, Business Standard: [Merchant held for manipulating weighing scale to dupe farmers](https://www.business-standard.com/article/pti-stories/merchant-held-for-manipulating-weighing-scale-to-dupe-farmers-118032400345_1.html)
3. Weighing News: [Four held for tampering with electronic weighing scales](https://www.weighingnews.com/news/greater-noida-four-held-for-tampering-with-electronic-weighing-scales-for-financial-gain)
4. Obozrevatel: [How to check if the scales in a store are rigged](https://eng.obozrevatel.com/section-life/news-how-to-check-if-the-store-has-tweaked-the-weights-a-clever-trick-16-01-2024.html)

---

<div align="center">

**Check the scale. Check the bill.**

</div>
