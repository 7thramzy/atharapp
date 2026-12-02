# PR #77 — Tasmi activity points and sharing completion

**Date:** 2026-12-02  
**Branch:** `agent/sharing/tasmi-practice-points`  
**Base:** `main` at `57cccd02dab7aba6ee568706f275d04912032541`  
**PR:** https://github.com/7thramzy/atharapp/pull/77

## Scope and implementation

- Extended the existing Arabic RTL PNG share-card renderer with emerald, parchment and midnight themes.
- Added optional reciter and source metadata while retaining surah/ayah metadata supplied by the ayah share screen.
- Text blocks are measured before rendering; the renderer does not truncate long ayah, translation or tafsir content with maxLines/ellipsis.
- Preserved PNG/XFile export through the existing conditional IO/Web implementations and the existing share_plus flow.
- Added optional reciter entry, card theme selection and an in-app image preview before the user confirms sharing. The card identifies Tanzil Project / tanzil.net / Uthmani v1.1 separately from the user-supplied translation/tafsir source.
- Updated the existing personal-impact integration and achievement share content to include tasmi points/events separately from reading and memorization; the tasmi UI labels the event as practice-only, not a correctness judgement.
- Added rendering coverage for alternate themes and Arabic metadata, plus ledger coverage proving different tasmi ranges create separate events.

## Existing behavior retained from PR #77

- A completed local tasmi transcription records a practice-only activity event.
- Five points are awarded once per exact surah/ayah range per local day.
- Duplicate submissions for the same range/day are ignored by the stable event ID.
- Invalid ranges are rejected against the imported canonical Quran dataset.
- Tasmi points and event counts remain separate from reading and memorization totals.
- No database schema or migration changes are introduced.

## Files changed

- `lib/core/database/athaar_feature_store.dart`
- `lib/features/quran_study/presentation/tasmi_screen.dart`
- `lib/features/sharing/athaar_share_card_service.dart`
- `lib/features/sharing/presentation/ayah_share_screen.dart`
- `lib/features/mvp/presentation/mvp_screens.dart` (existing PR #77 impact/share integration)
- `test/core/database/activity_points_idempotency_test.dart`
- `test/sharing/athaar_share_card_service_test.dart`
- `docs/agents/handoffs/issue-77.md`

## Validation

The GitHub file API was used to create commits on the feature branch. A local Flutter SDK / shell execution environment was not available in this session, so the following have **not** been run locally:

- `dart format`
- `flutter analyze`
- `flutter test test/sharing`
- `flutter test test/core/database/activity_points_idempotency_test.dart`
- Android, Windows and Web builds or native share-sheet acceptance tests.

The current `flutter-ci.yml` quality job runs `test/core/database` (covering the points ledger) but does not currently run `test/sharing`; a CI-owner change is needed to add that test target. No exact-head workflow run or status check is currently reported for this head. PNG tests verify PNG signature and decoded dimensions; long Arabic text coverage verifies the generated card grows with content. Pixel-level visual verification, Arabic shaping/diacritics review on target platforms and physical-device share testing remain required.

## Rights, privacy and migration impact

- Quran text remains the existing approved, verbatim Tanzil Uthmani v1.1 content; no new Quran text, translation, tafsir or recitation is fabricated or bundled.
- Translation/tafsir fields remain user-provided and require source attribution before inclusion.
- Share actions remain explicitly user-initiated; no progress or recording is uploaded by this change.
- No database schema, migration, app router, audio engine or dependency manifest changes.

## Known limitations / next action

- The repository does not currently contain a `lib/features/achievements/**` module; the existing personal-impact screen lives in `lib/features/mvp/presentation/mvp_screens.dart`. This PR retains that existing integration rather than creating an un-routed duplicate screen.
- A chronological points-history timeline is not exposed by the current feature-store API. Adding one would require a read query in `lib/core/database/**`, which was explicitly outside this task's allowed ownership. Request a database-owner follow-up for a paged, read-only activity-event query before implementing a timeline UI.

- Web share behavior depends on browser Web Share API support and fallback behavior; verify current supported browser matrix.
- Windows share_plus behavior requires an actual Windows run; conditional XFile creation is present but does not prove native share-sheet support.
- Review the new branch head with exact-head CI and perform platform visual/share acceptance before merge.


## Critical database blocker — owner authorization required

The current schema is version 3. `_createEngagementTables()` creates
`activity_events.event_type` with a CHECK constraint that permits only
`reading_completed` and `memorization_session_recorded`. The new
`recordTasmiSession()` insert uses `tasmi_session_recorded`, so SQLite
rejects the insert before `INSERT OR IGNORE` can provide idempotency. The
screen catches that exception; consequently no tasmi event or points are
stored. This is a schema mismatch, not a scoring calculation problem.

**Database migration implemented on the existing PR #77 branch.** Ramzy authorized
ownership of the database path on 2026-12-02. `lib/core/database/app_database.dart`
now advances Drift schema version 3 to 4 and rebuilds only `activity_events`,
expanding the CHECK constraint to include `tasmi_session_recorded`. Existing
ledger rows are copied with their original IDs, event types, references, points
and timestamps before the old table is replaced. The migration runs through
Drift's upgrade transaction; no other user tables are rebuilt or deleted.

### Migration and regression coverage

- Fresh databases create `activity_events` with all three supported event types.
- Existing schema-v3 databases upgrade through the dedicated v3-to-v4 path.
- `test/core/database/app_database_test.dart` recreates the v3 table and
  `PRAGMA user_version`, seeds reading and memorization ledger rows, reopens
  through the production migration, verifies every stored field is preserved,
  and confirms a tasmi event can be inserted afterward.
- The points contract remains unchanged: each valid distinct surah/ayah range
  earns **5 points once per local day**; two distinct ranges produce **10
  aggregate points**. Invalid ranges remain rejected.
- No scoring or event-ID semantics were changed.

### Current non-schema test coverage

`activity_points_idempotency_test.dart` covers 5 points for one valid range,
10 aggregate points for two different ranges, same-range same-day
idempotency, separate session history, and invalid ranges (out-of-bounds
ayah, invalid surah, zero start ayah, and reversed range). These tests exercise
the production Drift schema; they are expected to remain blocked until the
authorized v3-to-v4 migration is implemented.

### Validation status

The migration and regression test are committed, but the exact current PR #77
head has not yet produced a new CI run. Do not mark these tests green until
GitHub Actions runs the database regression suite and the tasmi points tests
against this exact head.

### CI validation

The active Flutter CI workflow runs the v3-to-v4 database migration regression
through `test/core/database`, and the dedicated sharing job runs the Arabic
ayah-card tests in `test/sharing`. Android debug and arm64 test-release,
Windows, and Web artifacts are built from the same PR head.
