# Handoff: Local User Data Backup, Restore & Wipe

- **Branch:** `feat/backup/local-user-data-backup`
- **Owner:** `@backup-team`
- **Base:** `origin/main` (`ae01a081b2ea65308d19170b885aace6864ee123`)

## Changed Paths

- `lib/features/backup/data/local_backup_service.dart`
- `lib/features/backup/presentation/backup_restore_screen.dart`
- `test/backup/local_backup_service_test.dart`
- `docs/agents/handoffs/backup-restore.md`

## Implemented Scope

1. **`LocalBackupService` (`lib/features/backup/data/local_backup_service.dart`)**
   - `exportBackupJson()`: Exports `schemaVersion: 1`, `exportedAtUtc`, `sha256` payload digest, and user-owned tables only (`local_settings`, `reading_positions`, `quran_bookmarks`, `quran_notes`, `memorization_progress`, `memorization_sessions`, custom `adhkar_items`, favorite `adhkar_item_metadata`, `adhkar_progress`, and `activity_events` as `activity_points`). Intentionally excludes `quran_surahs`, `quran_ayahs`, `quran_content_manifest`, OpenDua reference entries, tafsir, and audio.
   - `restoreBackupJson(String rawJson)`: Validates JSON shape, `schemaVersion`, `exportedAtUtc`, and `sha256` checksum (throwing `FormatException` on tampering/corruption), and executes an idempotent upsert inside `db.transaction(...)` without deleting Quran or reference adhkar datasets.
   - `wipeUserData()`: Deletes user-owned records and resets `local_settings` (`ar`, `system`) and `reading_positions` (`1:1`, `surah`) inside `db.transaction(...)` while preserving imported Quran and reference adhkar data.
2. **`BackupRestoreScreen` (`lib/features/backup/presentation/backup_restore_screen.dart`)**
   - Arabic/English (RTL/LTR) Material 3 screen with export (generate, copy, share), restore (paste + validate), and wipe (with explicit confirmation `AlertDialog`).
3. **Tests (`test/backup/local_backup_service_test.dart`)**
   - Covers export exclusion of Quran & OpenDua, full restore on a fresh DB, rejection of corrupted/tampered JSON & mismatched `sha256`, idempotent double-restore, and `wipeUserData` preserving reference data.

## Validation

- **Status:** Implemented; **not executed locally** because the Flutter/Dart SDK (`flutter`) is not installed in this Windows host environment (`C:\flutter\bin` absent).
- **Required in CI / dev environment:**
  - `flutter analyze lib/features/backup test/backup`
  - `flutter test test/backup/local_backup_service_test.dart`

## Known Gaps & Next Action

- `settings_screen.dart` and `router` were intentionally not modified per file ownership rules; the integration lead should wire `/backup` route and a Settings entry when ready.
- Run `flutter test test/backup/local_backup_service_test.dart` in CI/Codespaces to verify all 5 test cases pass.


## Follow-up — local reminder backup coverage (2026-12-06)

The backup envelope now includes the serialized local reminder configuration stored under `reminders.local.configs.v1`. Restore validates that the field is either null or a JSON list of objects and writes it through Drift inside the same transaction as the other user-owned data. Older schema-v1 backups without this optional field remain accepted. A null field clears reminder metadata to restore the default disabled reminders.

The user-data reset path now clears the reminder metadata key as well. Regression coverage was added for reminder configuration export, restore, and reset. Reminder schedules are not directly recreated by the backup service; the reminders feature's normal startup rescheduling path remains responsible for reconciling saved settings with OS notification schedules after restore/relaunch.

The JSON checksum is an integrity check, not encryption. Exported backups may contain personal notes and activity history; the UI must continue to make this clear before sharing or saving a backup.
