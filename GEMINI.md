# Aturan Project AudricTracker

Aturan permanen untuk seluruh pengembangan **AudricTracker** (`D:\Coding\Aplikasi Tracking kalori`). Wajib dipatuhi di setiap sesi tanpa pengecualian.

---

## 1. Aturan Mutlak UX Copy & Placeholder (Anti Over-Explain)
- **Clean, Modern, Profesional — Tanpa Over-Explain:** Setiap placeholder input, label, subtitle, helper text, tooltip, empty state, banner, dan pesan error di dalam aplikasi **TIDAK BOLEH** bertele-tele, menggurui, atau menjelaskan hal yang sudah jelas secara visual.
- **Ringkas & Langsung ke Inti:**
  - Label tombol: maksimal 1–2 kata kerja tegas (`Simpan`, `Scan Foto`, `Hitung Ulang`, `Sync`).
  - Placeholder input: cukup 1 contoh singkat atau frasa pendek (maks. 4–6 kata).
  - Empty state: maksimal 1 baris singkat + 1 tombol aksi.
  - Status/warning nutrisi: tonjolkan angka & indikator singkat (bukan paragraf panjang).
- **Contoh Acuan (Do vs Don't):**
  - ✅ Placeholder: `Nasi uduk, telur balado, es teh`
  - ❌ Placeholder: `Ketik makanan yang kamu makan hari ini secara lengkap agar AI dapat menghitung kalori...`
  - ✅ Empty state: `Belum ada catatan makan.`
  - ❌ Empty state: `Kamu belum mencatat makanan hari ini! Yuk mulai foto makananmu sekarang untuk melacak kalori...`
  - ✅ Info AI: `Asumsi: nasi 180g, minyak 1 sdm`
  - ❌ Info AI: `Berdasarkan analisis gambar menggunakan kecerdasan buatan kami, kami memperkirakan makanan ini...`
- **Bahasa:** Bahasa Indonesia santai, rapi, dan profesional dipadukan dengan istilah gizi umum (`Kalori`, `Protein`, `Karbo`, `Lemak`, `Serat`, `Gula`, `Natrium`, `kkal`).

---

## 2. Kunci Sistem Desain (Impeccable — Almanak Elevasi Harian)
- Arah visual resmi terkunci pada **Almanak Elevasi Harian** (`seed:75620466454c8641`, referensi `.impeccable/mocks/decision/assigned.html` dan `.impeccable/surfaces/lib-features-dashboard-dashboard-screen-dart.md`).
- **Native Android Material Design 3:** Gunakan komponen standar M3 (`NavigationBar`, 1 primary `FAB`, `Snackbar` dengan `Urungkan`, *edge-to-edge window insets*, *predictive Back*, target sentuh minimal `48×48 dp`, ukuran teks `sp` aman sampai `font_scale 1.3x`). Dilarang memasukkan kontrol/gaya iOS (*Cupertino*) atau template *AI slop* (cincin hijau klise / neon glow gelap).
- **Light & Dark Theme First-Class:** Kedua mode wajib dirancang setara memakai M3 `ColorScheme` (bukan sekadar invert warna).
- **Foto Makanan Warna Asli:** Thumbnail dan foto review tidak boleh diberi filter/scrim gelap yang mengubah warna asli makanan.

---

## 3. Kunci Arsitektur Database Supabase (Mudah Di-Query & Hemat Kuota)
- **Dilarang Menggabung Semua Data ke Satu Tabel / JSON Blob:** Pertahankan pemisahan **8 tabel relasional ternormalisasi** (`profiles`, `weight_logs`, `meals`, `meal_items`, `meal_item_micronutrients`, `favorite_meals`, `favorite_meal_items`, `packaged_products`) serta **3 SQL Views** (`v_daily_nutrition`, `v_weekly_nutrition`, `v_top_foods`) agar mudah di-query langsung di Supabase SQL Editor.
- **0 Byte Foto ke Supabase:** Foto makanan hanya disimpan lokal di perangkat HP (`local_image_path` di SQLite lokal). Tidak pernah menyimpan base64 foto di Postgres atau auto-upload foto ke cloud.
- **Offline-First & Delta Sync:** SQLite lokal (Drift) adalah sumber utama; sync ke Supabase bersifat opsional memakai delta cursor (`updated_at`) dan soft-delete (`deleted_at`), tanpa polling periodik.
- **Keamanan:** Semua tabel Supabase wajib mengaktifkan **Row-Level Security (RLS)** dengan policy `(select auth.uid()) = user_id`. `GEMINI_API_KEY` hanya boleh hidup di Supabase Edge Function Secret, tidak pernah di dalam kode Flutter/APK.

---

## 4. Modularitas & Kualitas Kode
- Terapkan struktur *feature-first* (`lib/core/` + `lib/features/<domain>/`) agar tidak ada file raksasa.
- Seluruh logika sains gizi (`BMR`, `TDEE`, `BMI WHO Asia-Pasifik`, `AKG`, koreksi porsi lokal) wajib berada di domain murni Dart dan terlindungi oleh unit test (`flutter test`).
