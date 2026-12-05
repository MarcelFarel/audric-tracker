---
version: 1
slug: "lib-features-dashboard-dashboard-screen-dart"
primary_target: "lib/features/dashboard/dashboard_screen.dart"
related_targets: []
---

# Surface Brief: AudricTracker Dashboard & Core Flows

- **Scope:** Android mobile application (`lib/features/dashboard/dashboard_screen.dart` and connected core logging/review/history/profile screens)
- **Visitor Mode:** Operate (native Android Material Design 3)
- **Primary User & Job:** Audric (personal daily analytical nutrition tracking in casual Indonesian + standard nutrition terms — calories, macros, fiber, WHO sugar/sodium limits, and 7 key vitamins/minerals)
- **Chosen Direction:** Almanak Elevasi Harian (Candidate 5, assigned by roll)
- **Chosen Sketch Reference:** `.impeccable/mocks/decision/assigned.html`

## Direction contract

- **THESIS:** AudricTracker maps a day's nutrition intake like an alpine elevation almanac — plotting cumulative caloric steps along an intraday time horizon against the TDEE ceiling while keeping fiber, WHO sugar/sodium caps, and 7 micronutrient percentages visible on the first viewport, refusing both sterile green-ring clinic templates and neon-dark fitness clichés.
- **OWN-WORLD:** Material Design 3 Android shell committed to Deep Alpine Teal (`#0E4D5C`) top energy band over Glacier Stone (`#F1F5F7` light / `#0F1419` dark) tonal bands separated by crisp hairline rules (`#D9E4E8` / `#223038`), `Roboto` M3 type scale paired with `Roboto Mono` strictly for right-aligned tabular numeric rails, mineral-coded data series (Cobalt `#1D6FA5` Protein, Ochre `#C98A1A` Carbs, Umber `#7A5C43` Fat, Forest `#2F7A4D` Fiber, Signal Vermilion `#C83E2B` reserved strictly for WHO sugar/sodium warnings), and unfiltered true-color meal thumbnails.
- **STORY:** Within 2 seconds of opening AudricTracker, Audric reads remaining daily calories, sees when today's calories landed along the 06:00–22:00 horizon, checks WHO sugar/sodium headroom and low micronutrients (e.g., Vitamin D), and logs the next meal in 1 tap via the primary M3 FAB (photo AI, natural Indonesian text, barcode/label scan, or offline favorite).
- **FIRST VIEWPORT:** M3 Top App Bar (`AudricTracker` + date selector pill) flowing seamlessly into the Deep Alpine Teal Hero Energy Band (dominant tabular remaining-kcal figure + intake/target column + compact Intraday Energy Horizon SVG/Canvas chart 06:00–22:00), followed by a flat 2×2 Macro & Fiber hairline band, a tinted WHO Limits (Sugar/Sodium badges) + 7-cell Micronutrient AKG strip, today's meal log rows with natural-color thumbnails, a single extended M3 FAB (`Foto / Catat`), and a 3-destination M3 NavigationBar (`Hari Ini`, `Riwayat`, `Profil`).
- **FORM:** Almanak Elevasi Harian (position 5 of 7 grounded directions; `seed:75620466454c8641`; code-led Operate Android build; raised with strict vertical decimal rails from `ikeda-datamatics`, decisive numeric scale hierarchy from `emigre-bitmap-specimen`, 1-tap camera-to-review photo anchor from `pop-culture-shelf-vertical-video-feed-surface`, and natural untinted meal photography from `aww2-zoo-gardens-guide-map`).
- **FINISH:** unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
