# AudricTracker

**Offline-first Android nutrition & calorie tracker built with Flutter, normalized 8-table SQLite/Supabase sync, and cost-optimized OpenRouter AI meal analysis.**

AudricTracker turns meal photos, natural-language Indonesian food descriptions, packaged barcodes, and nutrition labels into itemized macro & 7-micronutrient breakdowns—while keeping the phone's SQLite database as the instant source of truth with **0 bytes of photo egress** to the cloud.

---

## Live Mobile Screenshots (Real Device)

| Daily Dashboard (`Hari Ini`) | Itemized Review & 0-Token Edit | History & Top Foods (`Riwayat`) |
| :---: | :---: | :---: |
| <img src="docs/screenshots/dashboard.jpg" alt="AudricTracker Daily Dashboard" width="250" /> | <img src="docs/screenshots/meal-review.jpg" alt="AudricTracker Meal Review Screen" width="250" /> | <img src="docs/screenshots/history.jpg" alt="AudricTracker History Screen" width="250" /> |
| *Intraday energy curve, macro & AKG fiber bars, WHO sugar/sodium caps, and 7 micronutrients at a glance.* | *Per-item macro/gram editor, quick multiplier chips (`0.5x–2x`), `Hitung Ulang` diff bar, and undo-safe delete.* | *7-day / 30-day calorie trends, averages, search filter, and automatically ranked top foods.* |

---

## Architecture: Offline-First + OpenRouter AI

```mermaid
flowchart LR
    UI["Flutter Material 3 UI<br/>(Riverpod 3)"] --> Repo["NutritionRepository"]
    Repo <--> SQLite["Local SQLite (8 Normalized Tables)<br/>+ Compressed Meal Photos"]

    Repo --> Sync["SupabaseSyncService<br/>(Delta Sync & Token Refresh)"]
    Sync <-->|"JSON Only (0-Byte Photos)<br/>RLS + on_conflict Upsert"| PG["Supabase Postgres<br/>(8 Tables + SQL Views)"]

    UI -->|"768px@Q70 Photo / Text"| AI["FoodAiService<br/>(x-app-secret)"]
    AI --> EF["Supabase Edge Function<br/>(analyze-food · Deno)"]
    EF -->|"Strict JSON Schema +<br/>Mode-Aware Thinking"| OR["OpenRouter Fallback Chain<br/>Hydrogen → Flash 3.8 → Flash Lite"]

    UI -->|"EAN/UPC Barcode"| OFF["Open Food Facts API v2<br/>(+ Label Photo Fallback)"]
```

---

## Key Engineering Decisions

### 1. Offline-First Sync Integrity (Zero Cascade Data Loss)
* **True SQLite UPSERTs over `ConflictAlgorithm.replace`:** With `PRAGMA foreign_keys = ON` and `ON DELETE CASCADE` on `meal_items` and `meal_item_micronutrients`, `ConflictAlgorithm.replace` triggers `DELETE + INSERT`, silently wiping child rows during meal edits or cloud delta pulls. Both [`NutritionRepository.saveMealWithItems`](lib/core/database/nutrition_repository.dart) and [`SupabaseSyncService._pullTableDelta`](lib/features/sync/supabase_sync_service.dart) use explicit `INSERT ... ON CONFLICT(...) DO UPDATE SET ...` statements and soft-delete diffing (`deleted_at` + `sync_status = 'pending'`).
* **0-Byte Photo Egress:** Meal photos stay compressed on local storage (`local_image_path`), stripped from outbound sync payloads and excluded from inbound `meals` `ON CONFLICT` updates so device photos are never nulled out.
* **Conflict-Free Cloud Edge Cases:**
  * `weight_logs` resolves Postgres partial unique index `(user_id, logged_date) WHERE deleted_at IS NULL` by querying active remote IDs for pending dates and remapping local UUIDs before upsert (preventing `409 Conflict`).
  * `packaged_products` uses composite conflict target `on_conflict=user_id,barcode`.
  * Sync cursors track `maxRemoteUpdatedAt` / server `Date` headers instead of trusting device clocks, and `SyncAuthExpiredException` (`400`/`401`/`403`) is isolated from network/`5xx` errors so offline retries never wipe saved refresh tokens.

### 2. AI Cost, Latency & Token Optimization
* **~10x Cheaper `Hitung Ulang` (Re-analysis):** Instead of re-uploading full base64 images to `google/gemini-4-hydrogen`, [`MealReviewScreen._reanalyze`](lib/features/food_scan/meal_review_screen.dart) serializes the current item breakdown into a compact text summary (`mode: 'text'`), routing corrections to `google/gemini-3.8-flash` with **0 vision tokens**.
* **0-Token Local Adjustments:** Quick portion multiplier chips (`0.5x–2.0x`), direct gram scaling, and a full per-item macro/micronutrient editor (with automatic Atwater calorie fallback `4*P + 4*max(0, C - Fiber/2) + 9*F`) run purely locally.
* **Client Compression & Truncation Guards:** [`ImageHelper`](lib/core/utils/image_helper.dart) downscales meal photos to `768px @ Q70` (while keeping printed nutrition labels at `1024px @ Q80` for OCR clarity). [`analyze-food`](supabase/functions/analyze-food/index.ts) sets `max_tokens: 4096` for complex multi-item plates (`photo`) and `2000` for `text`, preventing partial JSON truncation and fallback double-billing.

### 3. Clinical Nutrition Guardrails
* **Non-Double-Counted TDEE:** [`NutritionCalculator.effectivePal`](lib/core/nutrition/nutrition_calculator.dart) separates baseline non-exercise activity (NEAT `1.20–1.75`) from structured weekly exercise (`+0.00` to `+0.30`, clamped `1.20–1.95`), preventing ~250–350 kcal/day overestimation.
* **Domain Standards:** WHO Asia-Pacific BMI cutoffs (`23.0` overweight / `25.0` obese), Katch-McArdle `3–70%` body-fat validation guard, clinical safety floors (`1500 kcal` male / `1200 kcal` female), and AKG Kemenkes RI / WHO daily caps.

---

## Tech Stack & Structure

* **Client:** Flutter `^3.14.0`, `material_ui`, `flutter_riverpod` v3, `sqflite` (`sqflite_common_ffi` for tests), `flutter_image_compress`, `mobile_scanner`
* **Backend:** Supabase Postgres (8 normalized tables + strict RLS, schema in [`0001_audric_tracker_schema.sql`](supabase/migrations/0001_audric_tracker_schema.sql)) + Deno Edge Function [`analyze-food`](supabase/functions/analyze-food/index.ts) via OpenRouter Chat Completions (`strict: true` JSON Schema)

```text
lib/
├── core/
│   ├── database/      # 8-table SQLite schema & transactional repository
│   ├── network/       # OpenRouter Edge Function & Open Food Facts v2 clients
│   ├── nutrition/     # BMR/TDEE/BMI/AKG calculators & domain models
│   └── utils/         # JPEG compressor & Indonesian formatters
├── features/
│   ├── dashboard/     # Intraday chart, macro/WHO bars, 7-micronutrient sheet
│   ├── food_scan/     # Camera preview, itemized 0-token editor, text AI, quick favorites
│   ├── barcode/       # EAN/UPC scanner with AI nutrition-label fallback
│   ├── history/       # 7D/30D calorie trends & top foods search
│   ├── onboarding/    # Multi-step biometric & formula setup
│   ├── profile/       # Weight logging, Supabase auth/sync & JSON export
│   └── sync/          # Two-way delta sync & token refresh engine
└── supabase/          # Postgres migrations & Edge Function
```

---

## Running Static Analysis & Tests

All core database, sync, AI parser, nutrition math, and widget flows are covered by automated tests (no Supabase credentials or physical device required; HTTP & SQLite run in-memory via `MockClient` and `sqflite_common_ffi`):

```bash
flutter pub get
flutter analyze
flutter test
```

**Verified Test Suite (`23/23` passing):**
* [`test/nutrition_calculator_test.dart`](test/nutrition_calculator_test.dart) — BMR formulas, WHO Asia-Pacific BMI, clinical safety floors, NEAT + exercise `effectivePal`, and portion/label scaling.
* [`test/local_db_repository_test.dart`](test/local_db_repository_test.dart) — 8-table SQLite persistence, soft-delete/restore, child soft-delete diff on meal edit, favorites, top foods, JSON export.
* [`test/supabase_sync_service_test.dart`](test/supabase_sync_service_test.dart) — Delta pull preserving `local_image_path` and child items, `weight_logs` same-date UUID remapping, `profiles` pull, and `SyncAuthExpiredException` handling.
* [`test/ai_response_parser_test.dart`](test/ai_response_parser_test.dart) — Structured JSON parsing, `X-Model-Used` / `X-Fallback-Reason` diagnostics, and `x-app-secret` header handling.
* [`test/widget_test.dart`](test/widget_test.dart) — Light/Dark theme and `1.3x` font-scale rendering across Dashboard, Intraday chart, Photo Preview, and Meal Review.
