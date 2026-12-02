# Handoff: Offline-First & Drift Migration QA (`agent/qa/offline-first-audit`)

**Agent:** `@offline-qa-team`  
**Branch:** `agent/qa/offline-first-audit` (branched from `origin/main` `ae01a081b2ea65308d19170b885aace6864ee123`)

## Changed Paths

- `docs/qa/offline-first-audit.md` — Comprehensive screen/service offline matrix, first-launch/reopen lifecycle audit, and Drift schema/migration review.
- `lib/core/database/app_database.dart` — Fixed `initializeDefaults()` so `localSettings` is only inserted if missing (`existingSettings == null`), preventing user `locale` and `themeMode` from being overwritten on every app reopen.
- `lib/main.dart` — Moved remote OpenDua catalogue fetch (`_syncOpenDuaCatalogue`) to post-`runApp()` background execution inside `addPostFrameCallback`, preventing up to 8 seconds of startup blocking on offline/slow/captive-portal first launches while keeping bundled `seed-v1.json` synchronous.
- `test/core/database/app_database_migration_test.dart` — Added Drift `v1 -> v3` and `v2 -> v3` migration tests (preserving pre-existing user rows) and `initializeDefaults()` reopen persistence test.
- `test/offline/offline_first_reopen_test.dart` — Added offline-first first-launch + reopen persistence test, widget smoke tests for core offline screens, and `QuranStudyRepository` offline/HTTP error handling tests.
- `docs/agents/handoffs/offline-qa.md` — This handoff document.

## Ownership & Constraints Check

- Did **not** modify `lib/features/adhkar/**`, `offline_recitation_store*`, `tasmi_*`, `pubspec.yaml`, `pubspec.lock`, `WORK_BOARD.md`, or `STATUS.md`.
- Did **not** alter Drift `schemaVersion` (`3`) or table definitions.

## Validation & Known Gaps

- **Local toolchain gap:** `flutter` / `dart` CLI is not installed in this local Windows worktree environment, so `flutter analyze` and `flutter test` could **not** be executed locally.
- **Status:** Implemented and committed on `agent/qa/offline-first-audit`; **not yet tested by CI or verified on a real device**.
- **Follow-up item (documented, not edited):** `QuranStudyRepository` (`lib/features/quran_study/data/quran_study_repository.dart`) HTTP calls have no `.timeout(...)`; left untouched to avoid overlap with `@audio-team`.

## Next Action

- Run CI (`flutter analyze` and `flutter test test/core/database/ test/offline/`) on `agent/qa/offline-first-audit` and review/merge via PR.
