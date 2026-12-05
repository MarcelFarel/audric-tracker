---
name: AudricTracker
description: Native Android analytical nutrition tracker built on Almanak Elevasi Harian and Material Design 3.
colors:
  alpine-teal: "#0E4D5C"
  alpine-teal-dark: "#0A2E38"
  alpine-cyan-line: "#8CE4F0"
  glacier-stone: "#F1F5F7"
  glacier-band: "#E7EFF2"
  alpine-night: "#0F1419"
  alpine-night-band: "#162028"
  surface-white: "#FFFFFF"
  hairline-light: "#D9E4E8"
  hairline-dark: "#263540"
  ink-primary: "#0F1D24"
  ink-muted: "#4A6470"
  protein-cobalt: "#1D6FA5"
  carbs-ochre: "#C98A1A"
  fat-umber: "#7A5C43"
  fiber-forest: "#2F7A4D"
  who-alert-fg: "#B42318"
  who-alert-bg: "#FDECE9"
  who-ok-fg: "#1E643B"
  who-ok-bg: "#E4F3EA"
  micro-low-amber: "#B45309"
typography:
  display:
    fontFamily: "Roboto Mono, monospace"
    fontSize: "38sp"
    fontWeight: 800
    lineHeight: 1.05
  headline:
    fontFamily: "Roboto, sans-serif"
    fontSize: "24sp"
    fontWeight: 700
    lineHeight: 1.2
  title:
    fontFamily: "Roboto, sans-serif"
    fontSize: "17sp"
    fontWeight: 800
    lineHeight: 1.25
  body:
    fontFamily: "Roboto, sans-serif"
    fontSize: "13.5sp"
    fontWeight: 400
    lineHeight: 1.4
  label:
    fontFamily: "Roboto Mono, monospace"
    fontSize: "11sp"
    fontWeight: 700
    lineHeight: 1.2
rounded:
  xs: "6dp"
  sm: "8dp"
  md: "12dp"
  lg: "16dp"
  pill: "20dp"
spacing:
  xs: "4dp"
  sm: "8dp"
  md: "12dp"
  lg: "16dp"
  xl: "20dp"
components:
  hero-band:
    backgroundColor: "{colors.alpine-teal}"
    textColor: "{colors.surface-white}"
    padding: "4dp 16dp 16dp"
  fab-primary:
    backgroundColor: "{colors.alpine-teal}"
    textColor: "{colors.surface-white}"
    rounded: "{rounded.lg}"
    height: "52dp"
  who-badge-warn:
    backgroundColor: "{colors.who-alert-bg}"
    textColor: "{colors.who-alert-fg}"
    rounded: "{rounded.xs}"
    padding: "3dp 8dp"
  who-badge-ok:
    backgroundColor: "{colors.who-ok-bg}"
    textColor: "{colors.who-ok-fg}"
    rounded: "{rounded.xs}"
    padding: "3dp 8dp"
---

# Design System: AudricTracker

## Overview

**Creative North Star: "Almanak Elevasi Harian"**

AudricTracker approaches daily nutrition tracking like a precision alpine weather and elevation almanac rendered in native Android Material Design 3. Instead of generic pastel fitness rings or dark neon dashboards, the interface anchors every screen in a committed Deep Alpine Teal top band over Glacier Stone tonal bands separated by crisp `1dp` hairline dividers.

Every choice serves analytical speed: remaining calories, cumulative intraday intake (06:00–22:00), macros and fiber, WHO sugar/sodium limits, and 7 AKG micronutrients remain scannable on the first viewport in both Light and Dark themes without nested card soup or decorative noise.

**Key Characteristics:**
- Native Android Material Design 3 shell (`NavigationBar`, single extended `FAB`, edge-to-edge insets, predictive Back, `Snackbar` with Undo).
- Signature move: **Intraday Energy Horizon** cumulative step curve against the daily TDEE horizon.
- Strict vertical tabular alignment (`Roboto Mono` reserved strictly for numeric measurements).
- Unfiltered true-color meal photography with zero dark scrims or color tints.
- Clean, modern, professional microcopy with zero over-explaining.

## Colors

Committed mineral and alpine utility tones where every color carries a fixed functional or nutritional meaning across both Light (`Glacier Stone`) and Dark (`Alpine Night`) themes (`lib/core/theme/app_theme.dart`).

### Primary
- **Deep Alpine Teal** (`#0E4D5C` Light / `#0A2E38` Dark shell, `#5AC4D4` Dark accent): Top App Bar, Hero Energy Band, primary Extended FAB, and active numeric emphasis.

### Secondary (Data Series)
- **Protein Cobalt** (`#1D6FA5` / `#5AA9E6`): Protein bars and badges.
- **Carbs Ochre** (`#C98A1A` / `#E5B04B`): Carbohydrate bars and indicators.
- **Fat Umber** (`#7A5C43` / `#C39C7B`): Fat bars and indicators.
- **Fiber Forest** (`#2F7A4D` / `#52B778`): Fiber progress and 100% AKG hit states.

### Semantic Alerts
- **WHO Alert Vermilion** (`#B42318` on `#FDECE9` Light; `#FCA5A5` on `#3B1816` Dark): Reserved strictly for WHO sugar/sodium thresholds (`>= 80%`) and calorie overrun states.
- **Micro Low Amber** (`#B45309` / `#FBBF24`): Highlights micronutrients under `50%` AKG adequacy.

### Neutral
- **Glacier Stone** (`#F1F5F7` Light / `#0F1419` Dark): Primary scaffold canvas.
- **Glacier Band** (`#E7EFF2` Light / `#162028` Dark): Tinted WHO limits & micronutrient strip.
- **Hairline Divider** (`#D9E4E8` Light / `#263540` Dark): `1dp` structural horizontal dividers replacing heavy card borders.

### Named Rules
**The Real-Job Color Rule.** Semantic data hues never appear as decoration; WHO Alert Vermilion is reserved exclusively for limit warnings and over-budget states.

## Typography

**Body & UI Font:** `Roboto` (Material Design 3 standard Android type scale, `sp` scalable to `1.3x`).
**Numeric Data Font:** `Roboto Mono` (`FontFeature.tabularFigures()`, strictly for calories, grams, mg/mcg, percentages, and timestamps).

**Character:** Calm native Android workhorse legibility paired with crisp tabular measurement rails so scanning 4 macros, 2 WHO limits, and 7 micronutrients takes a single glance.

### Hierarchy
- **Display Hero Metric** (`Roboto Mono`, `38sp`, `800`): Dominant daily remaining calorie readout in Hero Energy Band.
- **Headline** (`Roboto`, `24sp`, `700`): Onboarding & modal section titles.
- **Title** (`Roboto`, `14–17sp`, `700–800`): AppBar brand, section headers, meal titles.
- **Body** (`Roboto`, `12–13.5sp`, `400–600`): Nutrition row labels and metadata.
- **Data Rail** (`Roboto Mono`, `10–13sp`, `600–700`): Right-aligned gram/kcal/percentage values.

## Layout

- Compact portrait Android mobile layout (`360–430dp` primary width) with `16dp` horizontal page rhythm.
- Flat horizontal data bands separated by `1dp` hairline dividers instead of nested cards.
- Every horizontal label+value row uses `Expanded` + `TextOverflow.ellipsis` so `font_scale 1.3x` never causes `RenderFlex` overflow.
- Minimum `48×48 dp` interactive touch targets across all buttons, navigation destinations, and chips.

## Elevation & Depth

- Tonal surface hierarchy (`heroShell` → `canvas` → `bandSubtle` → `cardSurface`) replaces drop-shadow card stacks.
- Elevation is reserved strictly for Material 3 floating chrome: Extended `FAB` (`elevation: 3`), `BottomSheet`, and `SnackBar`.

## Shapes

- `6dp` WHO status badges; `8dp` micronutrient AKG cells; `10dp` natural meal thumbnails and Intraday chart well; `12dp` input fields and quick-log tiles; `16dp` primary Extended FAB; `20dp` top-sheet corners and date pill.

## Components

- **IntradayHorizonChart** (`lib/features/dashboard/widgets/intraday_horizon_chart.dart`): CustomPainter cumulative step curve (`06:00–22:00`) against dashed TDEE target line.
- **MicronutrientSheet** (`lib/features/dashboard/widgets/micronutrient_sheet.dart`): Modal bottom sheet showing 7 AKG nutrients with `mg/mcg` vs target and right-aligned `%`.
- **NavigationBar** (`lib/app.dart`): 3 M3 destinations (`Hari Ini`, `Riwayat`, `Profil`) with active primary-container pill indicator.
- **MealReviewScreen** (`lib/features/food_scan/meal_review_screen.dart`): Untinted photo anchor, live macro strip, itemized 1-tap multiplier chips (`0.5x`–`2x`), gram tap-editor, and optional AI re-analysis bar.

## Do's and Don'ts

- **Do** keep every placeholder, label, and empty state concise, modern, and professional without over-explaining (`GEMINI.md`).
- **Do** verify every screen in Light Mode, Dark Mode, and `1.3x` Android font scale.
- **Don't** add Cupertino/iOS controls, glowing neon rings, emoji icons, or nested card-in-card layouts.
- **Don't** apply dark scrims or color tints over real food photos.
