# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Stack

Flutter (Dart) with Material Design 3 for native Android mobile, Drift (SQLite) for offline-first local storage, and Supabase (normalized Postgres tables with RLS + Edge Functions calling Gemini 4 Hydrogen Interactions API) for AI food analysis and optional cloud sync. Barcode lookups use `mobile_scanner` + Open Food Facts API with an AI Nutrition Facts label photo fallback.

## Users

Primary user: Audric (personal daily use on an Android phone). Analytical, detail-oriented self-tracker who eats a mix of Indonesian home/warteg/restaurant meals and packaged foods, and actively monitors not only calories and macros (protein, carbs, fat), but also fiber, WHO sugar/sodium limits, and daily vitamin/mineral adequacy.

## Product Purpose

AudricTracker is a personal Android nutrition and calorie tracking app that calculates scientifically grounded daily targets (WHO / Mifflin-St Jeor / Katch-McArdle BMR, TDEE/PAL, WHO Asia-Pacific BMI, and AKG Kemenkes RI macro & micronutrient targets) and turns meal photos, natural Indonesian text descriptions, favorite logs, or packaged barcodes into transparent, item-by-item nutritional breakdowns.

Success means:
- Daily calorie, macro, fiber, WHO sugar/sodium caps, and vitamin/mineral adequacy are readable at a single glance without digging through hidden menus.
- Logging a mixed Indonesian plate by photo or text produces an itemized breakdown with fast local portion adjustment and honest confidence notes.
- All history works offline immediately on the phone, and optional Supabase sync stores clean, normalized relational tables that are effortless to query directly with SQL while keeping storage and egress lean.

## Positioning

Unlike generic calorie counters that hide micronutrients behind paywalls or guess a single opaque calorie number for Indonesian dishes, AudricTracker treats itemized meal breakdowns, WHO safety caps (sugar/sodium), fiber, and vitamin/mineral adequacy as first-class daily signals — backed by a transparent, SQL-queryable personal data model.

## Operating Context

- Used multiple times daily on an Android smartphone (portrait, one-handed use at meals — daylight, indoor cafés, evening dinners).
- Language: Casual Indonesian mixed with standard nutrition terms (`Kalori`, `Protein`, `Karbo`, `Lemak`, `Serat`, `Gula`, `Natrium`, `kkal`).
- Direct SQL inspection in Supabase SQL Editor for ad-hoc personal analytics (daily/weekly calorie & macro summaries, top consumed foods & calorie contributors, micronutrient trends).

## Capabilities and Constraints

- Confirmed MVP capabilities:
  - Scientific BMR/TDEE calculator (Mifflin-St Jeor default, WHO/FAO/UNU Schofield, optional Katch-McArdle) + WHO Asia-Pacific BMI + safety floor guardrails + AKG macro/micro targets.
  - Photo food analysis via Gemini 4 Hydrogen (`thinking_level: high` for photos, `medium` for text/labels; itemized breakdown + confidence + hidden-ingredient notes + instant local portion multiplier & item deletion + optional AI re-analysis note).
  - Natural-language Indonesian text logging + Favorites & quick repeat logging (100% offline).
  - Packaged food barcode scanning (`mobile_scanner` + Open Food Facts) with 1-tap AI fallback to read printed "Informasi Nilai Gizi" labels.
  - Offline-first local SQLite (Drift) + optional two-way Supabase cloud sync.
- Hard constraints:
  - Android mobile-only layout focus (native Material Design 3 ergonomics, edge-to-edge insets, predictive Back, 48dp touch targets, first-class Light & Dark themes, `sp` font scaling).
  - No API keys embedded in the APK; Gemini calls go through a Supabase Edge Function.
  - Photos compressed locally (<=1024px JPEG) for AI analysis and kept local by default (not uploaded to Supabase) to protect privacy and minimize cloud quota.
  - Supabase schema must be normalized into clean, descriptive, single-purpose tables (never one monolithic JSON blob table) optimized for direct SQL querying and minimal egress.
- Undecided product facts:
  - Whether Gemini API Key and Supabase project are already provisioned or will be set up during Phase 3/5.

## Brand Commitments

- Name: **AudricTracker**
- Voice: Clear, analytical, modern, professional, casual Indonesian + standard nutrition terms; honest about AI estimation uncertainty; zero hype, zero gamified gimmicks.
- **Strict Microcopy & Placeholder Rule (Binding):** Never over-explain in UI copy, placeholders, helper text, empty states, or labels. Keep every text element clean, modern, concise, and professional (e.g., short 1-line placeholders like `Nasi uduk, telur balado, es teh` and 1–2 word action buttons like `Simpan`, `Scan Foto`, `Hitung Ulang`).

## Evidence on Hand

- Clean greenfield workspace at `D:\Coding\Aplikasi Tracking kalori`.
- Local environment verified: JDK 17 and Android SDK (`adb`) installed; Flutter SDK to be installed in Phase 0.
- No pre-existing visual assets, mockups, or real user meal photos yet; demonstration data during design/verification will be realistic Indonesian meal samples labeled as sample data.

## Product Principles

1. **Analytical clarity over superficial simplicity:** Surface fiber, WHO sugar/sodium limits, and key vitamins/minerals cleanly alongside calories and macros without visual clutter.
2. **Honest estimation, instant control:** Always break AI estimates into individual food components with confidence indicators and let the user adjust portions locally in one gesture.
3. **Offline-first speed, queryable cloud hygiene:** The phone is the instant source of truth; cloud sync uses lean, human-readable relational tables built for real SQL queries.
4. **Native Android discipline:** Respect Material Design 3 patterns, touch ergonomics, system Back, font scaling, and true Dark/Light schemes.
5. **Scientific transparency:** Every target traces visibly to published formulas (Mifflin-St Jeor / WHO / AKG Kemenkes RI) with safe medical guardrails.

## Accessibility & Inclusion

- Minimum 48x48 dp touch targets with 8 dp spacing.
- All text uses scalable `sp` units and remains readable at 1.3x system font scale.
- WCAG AA contrast across both Light and Dark themes, including semantic warning/over-limit states (never relying on color alone — pair with numeric deltas and labels).
