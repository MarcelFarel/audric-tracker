# Product Requirements Document (PRD) — AudricTracker

| Atribut | Detail |
|---|---|
| **Nama Produk** | **AudricTracker** |
| **Platform** | Android Mobile (Portrait, Material Design 3 — Flutter) |
| **Target Pengguna** | Pribadi (Audric — pelacak gizi analitis & detail harian) |
| **Versi Dokumen** | v1.0 (MVP) |
| **Direktori Proyek** | `D:\Coding\Aplikasi Tracking kalori` |
| **Arah Visual** | Impeccable *Almanak Elevasi Harian* (`seed:75620466454c8641`) |

---

## 1. Latar Belakang & Masalah

Mencatat asupan makanan harian di Indonesia sering berhenti di tengah jalan karena dua masalah utama:
1. **Friksi input tinggi:** Masakan harian (warteg, nasi padang, masakan rumah) terdiri dari banyak komponen kecil sehingga input manual satu per satu terasa lambat.
2. **Data gizi terlalu dangkal atau terkunci:** Banyak aplikasi kalori hanya menonjolkan angka kalori besar, menyembunyikan **serat**, **batas gula & natrium WHO**, serta **vitamin & mineral**, dan tidak memberi kendali atas data pribadi untuk dianalisis sendiri.

**AudricTracker** memecahkan keduanya dalam satu aplikasi Android yang cepat, offline-first, transparan secara ilmiah, dan memiliki database cloud opsional yang bersih untuk di-query SQL kapan saja.

---

## 2. Tujuan Produk & Kriteria Sukses

| Tujuan | Metrik Keberhasilan (MVP) |
|---|---|
| **Kecepatan catat harian** | Log dari favorit/offline < 3 detik; log foto AI s/d simpan < 15 detik (termasuk koreksi porsi). |
| **Visibilitas gizi menyeluruh** | Kalori tersisa, 4 makro (Protein, Karbo, Lemak, Serat), batas Gula & Natrium WHO, dan 7 mikronutrisi terbaca langsung dari *first viewport* Dashboard. |
| **Transparansi sains** | Setiap target kalori & nutrisi dapat ditelusuri ke rumus (Mifflin-St Jeor / WHO / AKG Kemenkes RI) dengan pengaman batas bawah kalori. |
| **Efisiensi & kontrol data** | 100% fitur baca & log favorit jalan offline; sync Supabase memakai < 5 MB/bulan dan seluruh data utama dapat di-query 1 baris SQL lewat Views. |

---

## 3. Ruang Lingkup (Scope)

### In-Scope (Versi 1 — MVP)
- **F1:** Onboarding profil & kalkulator target gizi ilmiah (BMR, TDEE/PAL, BMI WHO Asia-Pasifik, safety floor, AKG makro & 7 mikronutrisi).
- **F2:** Dashboard harian *Almanak Elevasi Harian* (Hero Band kalori + *Intraday Energy Horizon*, 2×2 makro/serat, pita batas WHO + rel 7 mikronutrisi + sheet rincian AKG, daftar makan hari ini + Undo).
- **F3:** Analisis foto makanan via AI (`gemini-4-hydrogen`, `thinking_level: high/medium`) dengan breakdown **per komponen makanan**, tingkat keyakinan, asumsi bahan tersembunyi, dan **koreksi porsi lokal instan** (`0.5x`–`2x`, edit gram, hapus item, atau catatan hitung ulang AI).
- **F4:** Input teks bebas bahasa Indonesia (*natural language*) + sistem **Favorit & Riwayat Cepat** (100% offline).
- **F5:** Scan barcode produk kemasan (`mobile_scanner` + Open Food Facts + cache lokal) dengan **fallback 1-tap Foto Tabel Informasi Nilai Gizi** jika produk lokal belum terdaftar.
- **F6:** Riwayat harian (navigasi tanggal), ringkasan tren 7 & 30 hari, serta daftar makanan paling sering dimakan.
- **F7:** Profil, catat berat badan berkala (menawarkan hitung ulang TDEE otomatis), export JSON lokal, dan **opsional Cloud Sync Supabase** (8 tabel ternormalisasi + 3 SQL Views).

### Out-of-Scope (Bukan di MVP)
- Fitur sosial, leaderboard, streak gamifikasi, atau notifikasi agresif.
- Monetisasi / langganan multi-tenant (fokus 1 pengguna pribadi).
- Integrasi wearable pihak ketiga (Health Connect / Garmin / Strava) — dapat dipertimbangkan di v2.
- Upload & penyimpanan file foto makanan ke Supabase Storage (foto tetap lokal di HP).

---

## 4. Spesifikasi Fitur Fungsional

### F1. Onboarding & Kalkulator Nutrisi Ilmiah
- **Input profil:** Jenis kelamin, tanggal lahir/umur, tinggi (cm), berat badan (kg), opsional `% body fat`, level aktivitas harian, frekuensi olahraga/minggu, tujuan (`Turun BB -300/-500`, `Jaga BB`, `Naik BB +250/+400`), dan pilihan rumus BMR (`Mifflin-St Jeor` default, `WHO Schofield`, `Katch-McArdle`).
- **Output terhitung:**
  - `BMR`, `TDEE`, dan `Target Kalori Harian` (dengan batas aman minimal `1.200 kkal` wanita / `1.500 kkal` pria).
  - Status **BMI WHO Asia-Pasifik** (`<18.5` Kurus, `18.5–22.9` Normal, `23.0–24.9` Overweight, `>=25.0` Obesitas).
  - Target harian: `Protein (g)`, `Karbo (g)`, `Lemak (g)`, `Serat (g)`, batas `Gula WHO (<10% kalori / maks. 50g)`, batas `Natrium WHO (<2.000 mg)`, serta target AKG 7 mikronutrisi (`Vit A`, `Vit C`, `Vit D`, `Vit B12`, `Kalsium`, `Zat Besi`, `Kalium`).
- **Acceptance Criteria:** Mengubah berat badan, tujuan, atau rumus di Profil langsung memperbarui target dengan opsi tetap atau simpan sebagai target baru.

### F2. Dashboard "Hari Ini" (*Almanak Elevasi Harian*)
- **Header & Hero Band (`#0E4D5C`):** Pemilih tanggal, angka dominan kalori tersisa (`kkal sisa`), total masuk vs target, dan grafik **Intraday Energy Horizon** (`06:00–22:00`) yang memetakan lonjakan kalori tiap sesi makan terhadap garis TDEE.
- **Pita Makro & Serat:** Grid 2×2 (`Protein`, `Karbo`, `Lemak`, `Serat`) dengan angka rata kanan (`98 / 130g`) dan progress bar warna semantik tetap.
- **Pita Batas WHO & 7 Mikronutrisi:**
  - Badge status `Gula` & `Natrium` (berubah ke warna peringatan merah vermilion saat `>= 80%` atau melewati batas).
  - 7 sel persen AKG (`Vit A`, `Vit C`, `Vit D`, `B12`, `Ca`, `Fe`, `K`); ketuk untuk membuka *Bottom Sheet* berisi angka absolut (`mg`/`mcg`) vs target harian.
- **Daftar Log Makan:** Dikelompokkan kronologis dengan thumbnail foto natural, nama, jam, ringkasan makro kunci, label sumber (`Foto AI`, `Teks AI`, `Barcode`, `Favorit`), dan kalori rata kanan. Ketuk untuk edit/detail; hapus memunculkan `Snackbar` dengan aksi `Urungkan`.

### F3. Analisis Foto Makanan AI & Layar Koreksi Cepat
- **Alur:** Tap FAB `Foto / Catat` → pilih `Kamera` atau `Galeri` → kompres lokal (`<= 1024px`, JPEG kualitas 75, ~120–220 KB) → kirim ke Supabase Edge Function `analyze-food` (`gemini-4-hydrogen`, `thinking_level: high` untuk foto / `medium` untuk teks & label, `store: false`, strict JSON Schema).
- **Hasil yang ditampilkan di Layar Review:**
  - Foto asli di bagian atas (warna natural tanpa filter gelap).
  - Judul makan, badge keyakinan (`Tinggi` / `Sedang` / `Perkiraan`), dan 1 baris catatan asumsi singkat (mis. `Asumsi: nasi 180g, minyak 1 sdm`).
  - Daftar komponen makanan individual dengan kontrol **1-tap koreksi lokal** (pengali `0.5x`, `0.75x`, `1x`, `1.25x`, `1.5x`, `2x`, edit gram, hapus item) yang langsung menghitung ulang seluruh kalori, makro, & mikro **tanpa memanggil AI lagi**.
  - Kolom koreksi opsional + tombol `Hitung Ulang` bila ingin mengirim klarifikasi ke AI (mis. `Ini ikan kembung, bukan ayam`).
  - Pemilih sesi makan (`Sarapan`, `Makan Siang`, `Makan Malam`, `Cemilan` — otomatis sesuai jam) + toggle `Favorit`.

### F4. Input Teks Bebas & Favorit Offline
- **Teks Bebas:** 1 field teks bersih + tombol `Analisis` → memanggil `analyze-food` (`mode: "text"`) → masuk ke layar Review yang sama persis dengan hasil foto.
- **Favorit:** Menu yang ditandai favorit disimpan di `favorite_meals` + `favorite_meal_items`. Log ulang dari Favorit bekerja **100% offline** dalam 1–2 tap dengan opsi ganti pengali porsi sebelum simpan.

### F5. Scan Barcode & Fallback Foto Label Gizi
- Kamera live (`mobile_scanner`) membaca EAN-13 / EAN-8 / UPC.
- **Urutan lookup:** (1) Cache lokal `packaged_products` → (2) Open Food Facts API → (3) Jika tidak ditemukan, tampilkan 1 tombol `Foto Label Gizi` yang mengirim foto tabel *"Informasi Nilai Gizi"* ke `analyze-food` (`mode: "nutrition_label"`), menyimpan hasilnya ke `packaged_products`, dan masuk ke layar Review (dengan pilihan jumlah takaran saji, mis. `1 bungkus` / `0.5 bungkus`).

### F6. Riwayat & Analitik Mingguan
- Tab `Riwayat`: pemilih tanggal/kalender mini, grafik batang kalori 7 & 30 hari terhadap garis target, ringkasan rata-rata harian (`Kalori`, `Protein`, `Serat`, `Gula`, `Natrium`), pencarian log, dan daftar **Makanan Teratas** (*Top Foods*).

### F7. Profil, Catat Berat Badan & Cloud Sync Supabase
- Tab `Profil`: ringkasan BMI & BMR/TDEE, aksi cepat `Catat Berat`, pengaturan target/rumus, toggle tema (`Sistem` / `Terang` / `Gelap`), export backup JSON lokal, dan panel **Supabase Sync** (login akun pribadi opsional, status terakhir sync, tombol `Sync Sekarang`).

---

## 5. Standar UX Copy & Placeholder (Aturan Terkunci)

Seluruh teks di aplikasi wajib **clean, modern, profesional, dan anti *over-explain***.

| Lokasi UI | ✅ Teks yang Benar | ❌ Dilarang (Over-Explain) |
|---|---|---|
| Placeholder input teks AI | `Nasi uduk, telur balado, es teh` | `Ceritakan makanan dan minuman yang kamu konsumsi secara detail...` |
| Placeholder koreksi AI | `Contoh: nasi setengah, tanpa santan` | `Tulis catatan tambahan jika hasil deteksi AI kurang sesuai dengan...` |
| Empty state log hari ini | `Belum ada catatan makan.` | `Hari ini masih kosong nih! Yuk mulai foto makanan pertamamu...` |
| Empty state favorit | `Belum ada menu favorit.` | `Simpan makanan yang sering kamu makan sebagai favorit agar nanti...` |
| Banner error offline saat scan AI | `Offline. Gunakan Favorit atau input manual.` | `Koneksi internet tidak terdeteksi. Fitur AI memerlukan jaringan...` |
| Label tombol utama | `Simpan`, `Scan Foto`, `Hitung Ulang`, `Sync` | `Simpan ke Catatan Harian Sekarang`, `Mulai Analisis Foto dengan AI` |
| Catatan asumsi AI | `Asumsi: nasi 180g, minyak 1 sdm` | `Berdasarkan analisis visual foto, AI memperkirakan porsi nasi...` |

---

## 6. Kebutuhan Non-Fungsional

- **Performa:** Cold start ke Dashboard lokal < 1 detik; query harian SQLite < 50 ms; ukuran payload foto ke AI <= 250 KB.
- **Desain & Aksesibilitas Android:** Material Design 3 penuh, *edge-to-edge insets*, *predictive Back*, target sentuh >= `48×48 dp`, skala teks `sp` aman hingga `1.3x`, kontras WCAG AA pada Light & Dark theme.
- **Keamanan & Privasi:** Zero API key di APK; seluruh tabel Supabase dilindungi RLS `(select auth.uid()) = user_id`; `store: false` pada Gemini Interactions API; foto tetap lokal di HP.
- **Efisiensi Kuota Supabase:** 8 tabel ternormalisasi tanpa JSON blob + 0 byte foto + delta sync berbasis `updated_at` (estimasi < 5 MB/bulan untuk pemakaian pribadi).
