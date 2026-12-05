# Entity Relationship Diagram (ERD) & Skema Database — AudricTracker

Dokumen ini mendefinisikan struktur database **AudricTracker** untuk **Supabase (Postgres)** dan cerminan lokalnya di **Drift (SQLite)**.

### Prinsip Desain Database AudricTracker
1. **Ternormalisasi & Terpisah per Domain (8 Tabel):** Tidak ada tabel raksasa atau kolom JSON blob untuk data inti — setiap entitas punya nama tabel intuitif agar langsung mudah di-query manual di Supabase SQL Editor.
2. **Hemat Kuota & Egress:**
   - **0 byte foto di Supabase:** Foto makanan hanya disimpan lokal di HP (`local_image_path` hanya ada di SQLite lokal, tidak ada di Postgres).
   - **Mikronutrisi dipisah ke tabel `meal_item_micronutrients`:** Query kalori/makro harian tidak perlu memindai/mengirim 7 kolom vitamin & mineral.
3. **Offline-First Delta Sync:** Setiap tabel memakai `uuid` PK buatan klien, `updated_at` (`timestamptz`) sebagai cursor delta sync, dan `deleted_at` (`timestamptz`) untuk *soft delete* bebas konflik.

---

## 1. Entity Relationship Diagram (ERD)

```mermaid
erDiagram
    profiles {
        uuid id PK
        text display_name
        text gender
        date birth_date
        numeric height_cm
        numeric current_weight_kg
        numeric body_fat_pct
        text activity_level
        smallint exercise_days_per_week
        text bmr_formula
        text goal_type
        integer daily_calorie_target
        numeric protein_target_g
        numeric carbs_target_g
        numeric fat_target_g
        numeric fiber_target_g
        numeric sugar_limit_g
        numeric sodium_limit_mg
        timestamptz updated_at
    }

    weight_logs {
        uuid id PK
        uuid user_id FK
        date logged_date
        numeric weight_kg
        numeric body_fat_pct
        text note
        timestamptz updated_at
        timestamptz deleted_at
    }

    meals {
        uuid id PK
        uuid user_id FK
        date eaten_date
        timestamptz eaten_at
        text meal_slot
        text title
        text source
        text ai_confidence
        text ai_notes
        numeric total_calories
        numeric total_protein_g
        numeric total_carbs_g
        numeric total_fat_g
        numeric total_fiber_g
        numeric total_sugar_g
        numeric total_sodium_mg
        timestamptz updated_at
        timestamptz deleted_at
    }

    meal_items {
        uuid id PK
        uuid meal_id FK
        uuid user_id FK
        date eaten_date
        text food_name
        text food_category
        text portion_label
        numeric grams
        numeric portion_multiplier
        text barcode FK
        numeric calories
        numeric protein_g
        numeric carbs_g
        numeric fat_g
        numeric fiber_g
        numeric sugar_g
        numeric sodium_mg
        timestamptz updated_at
        timestamptz deleted_at
    }

    meal_item_micronutrients {
        uuid meal_item_id PK
        uuid user_id FK
        date eaten_date
        numeric vitamin_a_mcg
        numeric vitamin_c_mg
        numeric vitamin_d_mcg
        numeric vitamin_b12_mcg
        numeric calcium_mg
        numeric iron_mg
        numeric potassium_mg
        timestamptz updated_at
    }

    favorite_meals {
        uuid id PK
        uuid user_id FK
        text title
        text default_meal_slot
        numeric total_calories
        numeric total_protein_g
        integer use_count
        timestamptz updated_at
        timestamptz deleted_at
    }

    favorite_meal_items {
        uuid id PK
        uuid favorite_meal_id FK
        uuid user_id FK
        text food_name
        text food_category
        text portion_label
        numeric grams
        numeric calories
        numeric protein_g
        numeric carbs_g
        numeric fat_g
        numeric fiber_g
        numeric sugar_g
        numeric sodium_mg
        numeric vitamin_a_mcg
        numeric vitamin_c_mg
        numeric vitamin_d_mcg
        numeric vitamin_b12_mcg
        numeric calcium_mg
        numeric iron_mg
        numeric potassium_mg
        timestamptz updated_at
    }

    packaged_products {
        text barcode PK
        uuid user_id FK
        text product_name
        text brand
        numeric serving_size_g
        numeric calories_per_serving
        numeric protein_g
        numeric carbs_g
        numeric fat_g
        numeric fiber_g
        numeric sugar_g
        numeric sodium_mg
        text source
        timestamptz updated_at
    }

    profiles ||--o{ weight_logs : "records"
    profiles ||--o{ meals : "logs"
    profiles ||--o{ favorite_meals : "saves"
    profiles ||--o{ packaged_products : "caches"
    meals ||--|{ meal_items : "contains"
    meal_items ||--o| meal_item_micronutrients : "has_micros"
    favorite_meals ||--|{ favorite_meal_items : "contains"
    packaged_products ||--o{ meal_items : "referenced_by"
```

---

## 2. Kamus Data & Penjelasan 8 Tabel

### 2.1 `profiles`
Menyimpan biodata, preferensi rumus, dan target harian aktif (1 baris per akun).
- **PK:** `id` (`uuid`, mengacu ke `auth.users(id)` di Supabase).
- **Enum / Check Constraints:**
  - `gender`: `'male' | 'female'`
  - `activity_level`: `'sedentary' | 'light' | 'moderate' | 'active' | 'very_active'`
  - `bmr_formula`: `'mifflin_st_jeor' | 'who_schofield' | 'katch_mcardle'`
  - `goal_type`: `'cut_mild' | 'cut_standard' | 'maintain' | 'bulk_lean' | 'bulk_standard'`

### 2.2 `weight_logs`
Riwayat berat badan berkala agar mudah dikorelasikan dengan rata-rata kalori harian.
- **PK:** `id` (`uuid`).
- **Index:** `(user_id, logged_date desc)`.
- **Unik:** `unique (user_id, logged_date)` saat `deleted_at IS NULL` (1 entri utama per hari, bisa diperbarui).

### 2.3 `meals`
Header untuk setiap sesi makan (Sarapan / Makan Siang / Makan Malam / Cemilan). Menyimpan ringkasan total kalori & makro agar query harian langsung cepat tanpa selalu `JOIN` ke anak tabel.
- **PK:** `id` (`uuid`).
- **Kolom khusus lokal (SQLite saja, TIDAK dikirim ke Supabase):** `local_image_path` (`text`), `sync_status` (`'pending' | 'synced'`).
- **Enum / Check Constraints:**
  - `meal_slot`: `'sarapan' | 'makan_siang' | 'makan_malam' | 'cemilan'`
  - `source`: `'photo_ai' | 'text_ai' | 'barcode' | 'label_ai' | 'favorite' | 'manual'`
  - `ai_confidence`: `'high' | 'medium' | 'low' | null`
- **Index:** `(user_id, eaten_date desc)`, `(user_id, updated_at)`.

### 2.4 `meal_items`
Rincian setiap item makanan di piring (mis. `Nasi putih`, `Rendang sapi`, `Tempe orek`). Memungkinkan query analitis langsung seperti *"makanan apa yang paling sering dimakan?"* atau *"penyumbang gula terbesar"*.
- **PK:** `id` (`uuid`).
- **FK:** `meal_id` -> `meals(id) ON DELETE CASCADE`, `barcode` -> `packaged_products(barcode) ON DELETE SET NULL` (opsional).
- **Index:** `(meal_id)`, `(user_id, eaten_date desc)`, `(user_id, food_name)`.

### 2.5 `meal_item_micronutrients`
Relasi 1-ke-1 dengan `meal_items` khusus 7 mikronutrisi utama (`vitamin_a_mcg`, `vitamin_c_mg`, `vitamin_d_mcg`, `vitamin_b12_mcg`, `calcium_mg`, `iron_mg`, `potassium_mg`).
- **PK & FK:** `meal_item_id` -> `meal_items(id) ON DELETE CASCADE`.
- **Index:** `(user_id, eaten_date desc)`.
- **Alasan pemisahan:** Query daftar makan & makro tidak perlu menarik kolom vitamin/mineral sehingga egress & I/O tetap ramping.

### 2.6 `favorite_meals` & `favorite_meal_items`
Template menu yang sering dikonsumsi (mis. *Oatmeal Pisang + 2 Telur Rebus*). Dipisah menjadi header (`favorite_meals`) dan komponen (`favorite_meal_items`) agar 100% relasional tanpa JSON blob dan siap dilog ulang 100% offline.
- **FK:** `favorite_meal_id` -> `favorite_meals(id) ON DELETE CASCADE`.

### 2.7 `packaged_products`
Cache produk kemasan dari hasil scan barcode (Open Food Facts) maupun hasil baca AI atas tabel *"Informasi Nilai Gizi"* (`source = 'label_ai'`).
- **PK:** `(user_id, barcode)` di Postgres (atau `barcode` PK di SQLite lokal).
- **Manfaat:** Barcode yang sama tidak perlu memanggil API eksternal atau AI lagi.

---

## 3. Tiga SQL Views Siap Query (`security_invoker = true`)

Seluruh view memakai `WITH (security_invoker = true)` agar tetap menghormati RLS akun aktif secara otomatis:

| Nama View | Isi & Kegunaan |
|---|---|
| **`v_daily_nutrition`** | 1 baris per `eaten_date`: `meals_count`, `total_calories`, `calorie_target`, `calorie_diff`, `total_protein_g`, `total_carbs_g`, `total_fat_g`, `total_fiber_g`, `total_sugar_g`, `total_sodium_mg`, `sugar_over_who` (bool), `sodium_over_who` (bool), dan total 7 vitamin/mineral hari tersebut. |
| **`v_weekly_nutrition`** | Agregasi per minggu (`week_start = date_trunc('week', eaten_date)::date`): `days_logged`, rata-rata harian kalori/protein/serat/gula/natrium, dan total kalori mingguan. |
| **`v_top_foods`** | Agregasi dari `meal_items` aktif (`deleted_at IS NULL`) per `lower(trim(food_name))`: `food_name`, `times_eaten`, `avg_grams`, `total_calories`, `avg_calories`, `total_protein_g`, `total_fiber_g`, `total_sugar_g`, `last_eaten_date`. |

### Contoh Query Cepat di Supabase SQL Editor
```sql
-- Rekap harian 14 hari terakhir lengkap dengan status batas gula/natrium WHO
SELECT eaten_date, meals_count, total_calories, calorie_diff,
       total_protein_g, total_fiber_g, total_sugar_g, sugar_over_who,
       total_sodium_mg, vitamin_c_mg, vitamin_d_mcg
FROM v_daily_nutrition
WHERE eaten_date >= CURRENT_DATE - 14
ORDER BY eaten_date DESC;

-- Tren rata-rata mingguan 8 minggu terakhir
SELECT * FROM v_weekly_nutrition
ORDER BY week_start DESC
LIMIT 8;

-- Top 15 makanan penyumbang kalori terbesar
SELECT food_name, times_eaten, total_calories, avg_calories, total_protein_g, total_sugar_g
FROM v_top_foods
ORDER BY total_calories DESC
LIMIT 15;

-- Korelasi berat badan vs rata-rata kalori harian
SELECT w.logged_date, w.weight_kg, d.total_calories, d.total_protein_g
FROM weight_logs w
LEFT JOIN v_daily_nutrition d ON d.eaten_date = w.logged_date
WHERE w.deleted_at IS NULL
ORDER BY w.logged_date DESC
LIMIT 30;
```

---

## 4. Keamanan (RLS) & Estimasi Pemakaian Kuota Supabase

- **Row-Level Security (RLS):** Aktif di seluruh 8 tabel dengan policy tunggal:
  ```sql
  USING ((select auth.uid()) = user_id)
  WITH CHECK ((select auth.uid()) = user_id)
  ```
  *(Pada tabel `profiles`, kolomnya `id = (select auth.uid())`).*
- **Estimasi Ukuran Data Pribadi (1 Tahun Pemakaian — ~4 Sesi Makan/Hari):**
  - `meals`: ~1.460 baris × ~300 byte ≈ **0.44 MB**
  - `meal_items`: ~4.500 baris × ~220 byte ≈ **0.99 MB**
  - `meal_item_micronutrients`: ~4.500 baris × ~120 byte ≈ **0.54 MB**
  - Tabel lainnya (`profiles`, `weight_logs`, `favorite_*`, `packaged_products`): **< 0.2 MB**
  - **Total Database 1 Tahun:** **~2.2 MB** (hanya ~0.4% dari kuota gratis 500 MB Supabase).
  - **Total Egress Bulanan (Delta Sync, 0 Byte Foto):** **< 5 MB/bulan** (hanya ~0.1% dari kuota gratis 5 GB/bulan Supabase).
