# Adhkar Library Completeness — Handoff

**Branch:** `agent/adhkar/library-completeness-rebased`  
**Base:** `origin/main` (`57cccd02dab7aba6ee568706f275d04912032541`)  
**Owner:** `@adhkar-team`

## 1. Inventory & Gap Analysis

### Before this branch
- `assets/content/adhkar/seed-v1.json` contained **8 Quranic entries only**: 4 in `morning` (Ayat al-Kursi, al-Ikhlas, al-Falaq, an-Nas) and 4 in `evening` (same 4), sourced from Tanzil Uthmani v1.1 (`source_verified = 1`, `review_status = 'reviewed'`).
- **Missing offline categories:** `after_prayer` (بعد الصلاة), `sleep` (النوم), `waking` (الاستيقاظ), `travel` (السفر), `masjid` (المسجد), and `food` (الطعام) had **0 bundled offline entries**, and `morning` / `evening` lacked the non-Quranic Hisn al-Muslim adhkar when offline on first launch.
- `lib/main.dart` only fetched `https://opendua.org/v0.0.4/catalogue.json` when online on first launch, and `AthaarFeatureStore.importOpenDuaCatalogue` grouped them into combined tags (`opendua-morning-and-evening`, `opendua-sleep-and-waking`, `opendua-prayer-and-the-masjid`).

### Implemented in this branch
Extracted **103 verified-source recitation entries** from **OpenDua v0.0.4 (CC BY 4.0)** (`https://opendua.org/v0.0.4/catalogue.json`, based on *Hisn al-Muslim* by Sa'id ibn Ali ibn Wahf al-Qahtani) across all **8 required categories**, alongside the **8 existing Tanzil Quran Uthmani v1.1 entries** in `seed-v1.json` (111 total offline entries):

| Category ID | Arabic Name | Tanzil Quran (`seed-v1.json`) | OpenDua v0.0.4 (Hisn al-Muslim) | Total Offline |
| --- | --- | ---: | ---: | ---: |
| `morning` | أذكار الصباح | 4 | 22 | 26 |
| `evening` | أذكار المساء | 4 | 22 | 26 |
| `after_prayer` | أذكار بعد الصلاة | 0 | 14 | 14 |
| `sleep` | أذكار النوم | 0 | 16 | 16 |
| `waking` | أذكار الاستيقاظ | 0 | 4 | 4 |
| `travel` | أذكار السفر | 0 | 11 | 11 |
| `masjid` | أذكار المسجد | 0 | 3 | 3 |
| `food` | أذكار الطعام | 0 | 11 | 11 |
| **Total** | | **8** | **103** | **111** |

### Licensing, Attribution & Verification Boundaries
- `assets/content/adhkar/seed-v1.json` was **not modified**, preserving `test/core/database/athaar_feature_store_test.dart` (`expect(items, hasLength(8))`).
- OpenDua v0.0.4 entries preserve verbatim Arabic recitation text, exact `times` repetition counts, chapter title, and Hisn al-Muslim `sourceReference` number (`حصن المسلم (<chapterTitle>) — رقم <n> | OpenDua v0.0.4`).
- OpenDua v0.0.4 does not include separate hadith gradings/takhrij (`references: []`); per `AGENTS.md` and `docs/CONTENT_SOURCES.md`, **no gradings or takhrij were invented**, and all OpenDua entries remain `review_status = 'unreviewed'` and `source_verified = 0` until independent scholarly review.
- `entry-000075` (Ayat al-Kursi) and `entry-000076` (Three Quls) from OpenDua were excluded from `morning`/`evening` to avoid duplicating the canonical Tanzil Uthmani v1.1 entries in `seed-v1.json`.
- Only `step.type == 'recitation'` blocks were included; instruction/narration blocks were excluded.

## 2. Changed Files (strictly within ownership)
- `assets/content/adhkar/opendua-v0.0.4-core-categories.json` — Auditable JSON snapshot of the 103 curated OpenDua v0.0.4 entries with CC BY 4.0 attribution.
- `lib/features/adhkar/domain/adhkar_models.dart` — Pure Dart domain models (`AdhkarCategorySpec`, `AdhkarSeedEntry`).
- `lib/features/adhkar/data/adhkar_seed_catalog.dart` — Compiled offline Dart catalog generated from `opendua-v0.0.4-core-categories.json` (no `pubspec.yaml` edit required).
- `lib/core/database/athaar_feature_store.dart` — Coordinator-approved update to `importOpenDuaCatalogue` to deduplicate against `core-*` curated entries using stable source identity (`<entryId>-<variationId>-<duaId>` / normalized text), migrating any `is_favorite` and `adhkar_progress` without duplicates.
- `lib/features/adhkar/data/adhkar_library_repository.dart` — Riverpod-provided repository that idempotently seeds all 8 categories and 103 entries into Drift (`adhkar_categories`, `adhkar_items`, `adhkar_item_metadata`) while preserving user `adhkar_progress` and `is_favorite`, and migrates/removes any pre-existing duplicate `opendua-*` rows.
- `lib/features/adhkar/presentation/adhkar_library_screen.dart` — Updated to load and seed via `adhkarLibraryRepositoryProvider`, ordering the 8 core category chips first.
- `test/adhkar/adhkar_library_completeness_test.dart` — Unit & Drift integration tests verifying 8-category coverage, non-empty Arabic text, source attribution, no duplicate IDs/texts, no overlap with `seed-v1.json`, offline Drift seeding idempotency, and bidirectional deduplication with `importOpenDuaCatalogue()`.
- `docs/agents/handoffs/adhkar-library.md` — This handoff document.

## 3. Validation Status & Known Gaps
- **Python catalog validation:** Passed (`103` unique entries across all 8 categories, zero duplicate IDs, zero duplicate Arabic texts per category, all `reviewStatus == 'unreviewed'`, all with `حصن المسلم` source reference).
- **Flutter/Dart tests & analyzer:** Not yet confirmed on the current rebased PR head. PR #74 triggers Flutter CI, but the current workflow does not include `test/adhkar/**`; CI owner follow-up is tracked in #75. Do not claim these tests passed until that job runs.
- **Regression hardening:** Added stable source-key matching, category-scoped unique-only text fallback, and tests for cross-category ambiguity. The repository's first-launch seed migration applies the same ambiguity guard.
- **OpenDua scholarly review:** OpenDua entries remain `unreviewed` (`source_verified = 0`) until qualified scholarly review is completed.

## 4. Next Action
1. Add and execute the adhkar test target through CI issue #75, then rerun the full CI suite on PR #74's exact head.
2. Complete independent scholarly review before changing any entry to reviewed/verified.
3. Confirm clean-install airplane-mode seeding and visual behavior on Android and Windows.
4. Integration lead reviews file ownership, attribution, CI results and device evidence before merging.

### CI validation

The dedicated `test/adhkar` suite covers catalogue completeness, source metadata,
repeat-safe seeding, overlap migration, category-scoped matching, Arabic
diacritic-insensitive search, and preservation of progress and favorites.
Generated platform folders are CI outputs and are not part of the feature's
source-of-truth content.
