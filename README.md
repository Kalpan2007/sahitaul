# SahiTaul

**Your phone checks the shop's weighing scale and your bill.**

| | |
|---|---|
| **Hackathon** | iQOO Builders Cup – India Edition, December 2026 |
| **Track** | FinTech and Commerce |
| **Team** | Team Garuda |
| **Platform** | Android |
| **Status** | Idea stage. This document is the plan. No app code has been written yet. |

> *Sahi taul* means "correct weight" in Hindi.

---

## Contents

1. [The problem](#1-the-problem)
2. [Who it is for](#2-who-it-is-for)
3. [Our solution](#3-our-solution)
4. [How the scale check works](#4-how-the-scale-check-works)
5. [What the phone does](#5-what-the-phone-does)
6. [What is new](#6-what-is-new)
7. [App screens](#7-app-screens)
8. [Architecture](#8-architecture)
9. [How each part works](#9-how-each-part-works)
10. [Tech stack](#10-tech-stack)
11. [Live demo](#11-live-demo)
12. [Testing plan](#12-testing-plan)
13. [Build plan](#13-build-plan)
14. [Business model](#14-business-model)
15. [Limits and risks](#15-limits-and-risks)
16. [Privacy and fairness](#16-privacy-and-fairness)
17. [Future plans](#17-future-plans)
18. [Team](#18-team)
19. [Sources](#19-sources)

---

## 1. The problem

In India, a lot of daily shopping is sold loose and by weight: vegetables, fruit, grains, sweets and meat. The customer sees a number on the scale, hears a price, and pays.

Two things can go wrong:

- **The scale is wrong.** It may be badly set, or rigged on purpose.
- **The bill is wrong.** Weight × rate is worked out quickly in someone's head.

The customer has no easy way to check either one.

This does happen:

- In Bengaluru, police arrested 17 shopkeepers after finding chips fitted inside weighing machines. Ration shops, scrap shops and meat stalls were among them. [[1]](#19-sources)
- In Greater Noida, police arrested four people accused of rigging weighbridges with chips and remote controls across several states. [[2]](#19-sources)
- In Madhya Pradesh, a grain merchant was arrested after a farmer said a remote control was used to show less weight for his wheat. [[3]](#19-sources)

Honest shopkeepers lose too, because they have no simple way to prove that their scale is right.

## 2. Who it is for

| User | What they need |
|---|---|
| **Daily shoppers** (main user) | Know the bill is right, and check the scale when in doubt |
| **Honest shopkeepers** | Show customers that their scale is correct |
| **People selling scrap** | Check they are paid for the full weight |
| **Small farmers** | Check the scale before selling produce |

We are building for **daily shoppers at small counter scales first**. Scrap and farm scales are bigger and need a heavier test weight. See [Limits and risks](#15-limits-and-risks).

## 3. Our solution

SahiTaul does two jobs.

### Job 1: Check the bill (every day)

1. Point the camera at the scale. The app reads the weight.
2. Say the item and rate: *"tomato 40 rupees kilo"*.
3. The app shows the correct bill and saves it.

### Job 2: Check the scale (when in doubt)

1. Weigh the **phone alone**.
2. Weigh the **goods alone**.
3. Weigh the **phone on top of the goods**.
4. The app compares the readings with the phone's real weight and gives a result.

| Result | Meaning |
|---|---|
| 🟢 **OK** | The readings match the phone's real weight |
| 🟡 **Check again** | There is a small difference. Repeat the test. |
| 🔴 **Scale looks wrong** | There is a clear difference, and it appeared twice |

The app never says "this shop is cheating". It shows the numbers and lets the customer decide.

## 4. How the scale check works

Every phone has a fixed weight that does not change from shop to shop. That makes it a test weight people already carry.

### The readings

| Symbol | Meaning |
|---|---|
| `P` | Real weight of the phone, saved during setup |
| `A` | Scale reading with the phone alone |
| `G` | Scale reading with the goods alone |
| `T` | Scale reading with the goods and phone together |

### The formulas

A wrong scale usually has one or both of these errors:

- **Percentage error:** it shows, for example, 10% extra on everything.
- **Fixed error:** it adds, for example, 100 g every time.

```text
Scale factor    k = (T - G) / P          1.00 means correct
Fixed error     b = A - (T - G)          0 g means correct
Real weight     W = (G - b) / k
Overcharge        = (G - W) × rate per gram
```

### Examples

Phone weight `P` = 210 g. Real goods weight = 1,000 g. Rate = ₹40 per kg. The scale shows steps of 5 g.

| Scale | A | G | T | Factor `k` | Fixed error `b` | Estimated real weight | Overcharge |
|---|---|---|---|---|---|---|---|
| Correct | 210 g | 1,000 g | 1,210 g | 1.00 | 0 g | 1,000 g | ₹0 |
| Shows 10% extra | 230 g | 1,100 g | 1,330 g | 1.10 | 0 g | about 1,004 g | about ₹4 |
| Adds 100 g | 310 g | 1,100 g | 1,310 g | 1.00 | 100 g | 1,000 g | ₹4 |

### Why we need all three readings

- With **only the phone on top**, a scale that always adds 100 g looks correct, because both readings have the same extra 100 g.
- With **only the phone alone**, a scale that is rigged just for heavier weights can be missed.

### How small an error can it find?

This depends on the scale's step size, which is the smallest change it can show. Rounding alone can shift `T - G` by up to one step.

| Scale step | Rounding error with a 210 g phone | We show red only above |
|---|---|---|
| 2 g | about 1% | about 2% |
| 5 g | about 2.4% | about 5% |
| 10 g | about 4.8% | about 10% |
| 20 g | about 9.5% | about 19% |

Our rule for percentage errors: **green** within the rounding error, **yellow** up to twice that, and **red** only above it and only after a second test agrees. Fixed errors follow the same idea, with their own limit based on the step size.

### Setting the phone's weight

The weight on a spec sheet does not include the case or screen guard. So during setup, the user weighs the phone **with its case** on a scale they trust. The app saves that number. If the case changes, the user does the setup again.

## 5. What the phone does

| Phone feature | How SahiTaul uses it |
|---|---|
| **Camera** | Films the scale's display |
| **On-device AI** | Reads the digits from live video |
| **Microphone** | Takes the item name and rate by voice |
| **The phone's own weight** | Works as the test weight |
| **Local storage** | Saves bills and scale checks on the phone |
| **Speaker and vibration** | Gives the result without the user having to read the screen |

No extra hardware is needed. The core check is designed to work without internet.

**One practical point:** while the phone is on the scale, it cannot film the display. For those readings, the user says or types the number. If a friend has a phone, that phone can film instead.

## 6. What is new

| What exists today | How SahiTaul is different |
|---|---|
| Apps that claim to turn the phone into a weighing scale | We do not weigh things with the phone. We test the shop's scale. |
| Apps that guess weight from a photo | We use a real weight and simple maths, not a guess |
| The known tip of weighing your phone to test a scale [[4]](#19-sources) | The tip is manual. We handle fixed errors, percentage errors and step size, and show the cost in rupees. |
| Calculator and expense apps | The weight comes from the camera and the rate from voice |

We did not invent the idea of using a phone as a known weight. Our work is turning it into a complete app for daily shopping. We searched for an app that does this and did not find one.

## 7. App screens

| Screen | What it shows |
|---|---|
| **Setup** | Save the phone's weight, choose a language |
| **Home** | Two buttons: *Check bill* and *Check scale* |
| **Check bill** | Camera view, detected weight, spoken rate, final amount |
| **Check scale** | Three guided steps with a picture for each |
| **Result** | Green, yellow or red, with all the readings and the maths |
| **History** | Past bills and total spending |

Every number the AI reads can be corrected by hand.

## 8. Architecture

```mermaid
flowchart TD
    CAM[Camera] --> READ[On-device digit reader]
    READ --> VOTE[Combine several frames]
    MIC[Microphone] --> STT[Speech recognition]
    STT --> PARSE[Find item and rate]
    KEY[Keypad backup] --> CONFIRM
    VOTE --> CONFIRM[User confirms numbers]
    PARSE --> CONFIRM
    CONFIRM --> BILL[Bill calculator]
    CONFIRM --> CHECK[Scale check]
    WEIGHT[Saved phone weight] --> CHECK
    BILL --> RESULT[Result screen]
    CHECK --> RESULT
    RESULT --> DB[(Local database)]
```

### Scale check flow

```mermaid
sequenceDiagram
    actor U as User
    participant App as SahiTaul
    participant S as Shop scale
    U->>S: Place phone alone
    U->>App: Say or type reading A
    U->>S: Place goods alone
    App->>S: Camera reads G
    U->>S: Place phone on top of goods
    U->>App: Say or type reading T
    App->>App: Work out factor and fixed error
    App->>U: Show OK, check again, or scale looks wrong
```

## 9. How each part works

### 9.1 Reading the scale display

This is the hardest part. Shop scales often use glowing seven-segment digits. They flicker, reflect light, and can confuse normal text readers.

1. The user lines up the display inside a box on the screen.
2. The app crops and straightens that area.
3. It improves the contrast.
4. A small on-device model reads each digit and the decimal point.
5. The app reads several frames and keeps the most common answer.
6. If the frames do not agree, it asks the user to type the number.

### 9.2 Understanding the rate

The user speaks naturally. The app finds the item, price and unit.

| User says | App understands |
|---|---|
| "Tomato 40 rupees kilo" | Tomato, ₹40 per 1 kg |
| "Aloo tees rupaye kilo" | Potato, ₹30 per 1 kg |
| "Paneer 90 rupees pav" | Paneer, ₹90 per 250 g |

We start with Hindi and English. Some phones need a language pack for offline speech. If voice does not work, the user types the rate.

### 9.3 The calculations

The bill and the scale check use plain code, not AI. The same numbers always give the same result, and every step can be shown on screen.

**AI reads the numbers. Simple maths makes the decision.**

### 9.4 Saved data

| Data | Fields |
|---|---|
| **Phone profile** | Phone weight, case note, date set |
| **Bill** | Item, weight, rate, amount, date |
| **Scale check** | Readings A, G and T, scale step, result, date |

## 10. Tech stack

| Part | Planned choice | Why |
|---|---|---|
| App | React Native with TypeScript | The team knows this well, so it is faster to build |
| Camera | Kotlin module with CameraX | Better control over live video |
| Image clean-up | OpenCV | Cropping, straightening and contrast |
| Digit reading | Small model on LiteRT | Runs on the phone |
| Voice | Android speech recognition | Already built into many phones |
| Storage | SQLite | Works offline |
| Demo scale | Load cell, HX711 and ESP32 | Lets us build a scale that we can rig |

Open-source libraries and models will be credited here as we add them.

## 11. Live demo

**On the table:** one correct scale, one scale we have rigged to show 10% extra, and some vegetables.

1. A team member buys 1 kg of tomatoes on the rigged scale.
2. SahiTaul reads the weight, hears the rate and shows the bill.
3. A judge puts **their own phone** on the correct scale to get its real weight.
4. The same phone goes on the rigged scale, alone and then on top of the tomatoes.
5. SahiTaul shows "Scale looks wrong" and the overcharge in rupees.

**Why this demo is strong:** the judge uses their own phone and can check the maths themselves.

**Backups:** typed numbers if the camera or voice fails, and a recorded video of the full flow.

## 12. Testing plan

These are targets, not results. We will add real results after testing.

| Test | Target |
|---|---|
| Digit reading on 10 different scale displays | 95% of confirmed readings correct |
| Correct scale shown as red | 0 times in 50 tests |
| Scale rigged by 10%, with a 5 g step, shown as red | At least 48 of 50 tests |
| Rate understood in a noisy place | At least 80%, with keypad backup |
| Time for a bill check | Under 10 seconds |
| Time for a scale check | Under 45 seconds |

Wrongly blaming a correct scale is the worst mistake this app can make, so that target is zero.

## 13. Build plan

### Prototype round: 16–20 December 2026

| Day | Work | Done when |
|---|---|---|
| **1** | App screens, bill maths, keypad | A bill can be checked by typing |
| **2** | Camera and digit reading | The app reads a real scale display |
| **3** | Voice input and scale check | All three steps give a result |
| **4** | Rigged demo scale, testing at 5–10 real shops | We have real test numbers |
| **5** | Fixes, video and documents | The full demo works three times in a row |

### Final, if selected: 26–27 December 2026, Bengaluru

- Run and tune the app on the iQOO 16
- Improve digit reading speed and battery use
- Practise the live demo with different phones

### Planned repo structure

```text
sahitaul/
├── README.md
├── app/              React Native app
├── android-camera/   Kotlin camera and digit reading
├── core/             Bill and scale check maths, with tests
├── model/            Digit model and training notes
├── demo-scale/       ESP32 code for the rigged scale
└── docs/             Test results and images
```

## 14. Business model

| Customer | Offer | Price |
|---|---|---|
| **Shoppers** | Bill check, scale check, spending history | Free |
| **Shops** | "Sahi Taul" trust badge with regular checks | Small monthly fee |
| **Markets and store chains** | Dashboard of regular scale checks | Yearly plan |

We have not tested prices with shopkeepers yet. We plan to ask them during the Day 4 shop visits.

The badge would only mean that a scale passed SahiTaul's check. It would not replace the official government stamp.

## 15. Limits and risks

| Limit or risk | What we do about it |
|---|---|
| Small errors cannot be found, because scales round their readings | Show the limit for each step size and never claim more |
| Bigger scales, such as those for scrap and grain, often show larger steps | Tell the user the phone is too light, and look at heavier known weights later |
| A seller with a remote can switch the cheating off during the test | Admit it clearly. The test lowers the risk but does not remove it. |
| Scale display is hard to read | Use several frames, then keypad backup |
| Phone weight changes with a new case | Easy setup again |
| Customer feels awkward testing a scale | Make it quick, and let shops offer the test themselves |
| Phone could get wet or dirty on the scale | Remind the user to wipe the scale or use a clean bag, and reset it to zero |

## 16. Privacy and fairness

- Bills and scale checks stay on the phone by default.
- Video frames are used to read the number and are not saved.
- No login is needed for the main features.
- The app does not publicly name or rate a shop from one test.
- The result is a guide for the customer. It is not an official inspection or legal proof.

## 17. Future plans

1. Gujarati, Kannada, Tamil and more languages
2. Heavier known weights for scrap and farm scales
3. Trust badge for shops
4. Help with filling an official complaint when a scale fails repeatedly
5. Price comparison using the user's own past bills

## 18. Team

**Team Garuda**

- Kalpan Kaneriya
- Dax Patel
- Arya Patel

## 19. Sources

1. Deccan Herald: [Weighing scale racket in Bengaluru busted by Kamakshipalya police](https://www.deccanherald.com/india/karnataka/bengaluru/weighing-scale-racket-in-bengaluru-busted-by-kamakshipalya-police-1201713.html)
2. Weighing News: [Greater Noida: Four held for tampering with electronic weighing scales](https://www.weighingnews.com/news/greater-noida-four-held-for-tampering-with-electronic-weighing-scales-for-financial-gain)
3. Business Standard / PTI: [Merchant held for manipulating weighing scale to dupe farmers](https://www.business-standard.com/article/pti-stories/merchant-held-for-manipulating-weighing-scale-to-dupe-farmers-118032400345_1.html)
4. Obozrevatel: [How to check if the scales in a store are rigged](https://eng.obozrevatel.com/section-life/news-how-to-check-if-the-store-has-tweaked-the-weights-a-clever-trick-16-01-2024.html)
