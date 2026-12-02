# Handoff: Local Offline-First Adhkar & Quran Reminders (`feat/reminders/local-adhkar-reminders`)

**Agent:** `@reminders-team`  
**Branch:** `feat/reminders/local-adhkar-reminders` (branched from `origin/main` `57cccd0`)

## Changed Paths

- `lib/features/reminders/data/local_reminders_repository.dart` — Offline-first `LocalRemindersRepository`, `LocalReminderConfig`, `ReminderScheduler` interface, `AthaarReminderScheduler` default implementation wrapping `AthaarNotifications`, `ReminderScheduleStatus` / `ReminderApplyResult`, and Riverpod providers (`reminderSchedulerProvider`, `localRemindersRepositoryProvider`).
- `lib/features/reminders/presentation/local_reminders_screen.dart` — Arabic/English (RTL/LTR) UI (`LocalRemindersScreen`) to view permission status, request OS notification permission, toggle reminders locally, and edit reminder times via `showTimePicker`.
- `test/reminders/local_reminders_repository_test.dart` — Unit/persistence tests covering Drift in-memory and reopened persistence without network, `cancel` before `scheduleDaily` deduplication, `cancel` on disable, `permissionDenied` & `UnsupportedError` handling, `(0..23)`/`(0..59)` time bounds validation, and corrupted metadata fallback.
- `test/reminders/local_reminders_screen_test.dart` — Widget tests covering Arabic RTL, English LTR, permission request flow, switch toggling when denied/granted, and 2.0x text-scale light/dark layout stability.
- `docs/agents/handoffs/local-reminders.md` — This handoff document.

## Ownership & Constraints Check

- Modified **only** `lib/features/reminders/**`, `test/reminders/**`, and `docs/agents/handoffs/local-reminders.md`.
- Did **not** modify `pubspec.yaml`, `pubspec.lock`, `lib/core/database/**`, `lib/core/notifications/**`, `lib/app/**`, `lib/l10n/**`, `WORK_BOARD.md`, or `STATUS.md`.
- Did **not** alter Drift `schemaVersion` (`3`) or table definitions; configs are persisted in the existing `app_metadata` table under key `reminders.local.configs.v1`.
- 100% offline-first: zero network calls, zero Firebase dependencies.

## Validation & Known Gaps

- **Local toolchain gap:** `flutter` / `dart` CLI is not installed in this local Windows worktree environment, so `flutter analyze` and `flutter test` could **not** be executed locally.
- **Router integration (out of owned scope):** `LocalRemindersScreen` is ready for route wiring in `lib/app/router/app_router.dart` by the integration lead if/when replacing or complementing `/notifications`.
- **Status:** Implemented and committed on `feat/reminders/local-adhkar-reminders`; **not yet tested by CI, merged, deployed, or verified on a real device**.

## Next Action

- Run CI (`flutter analyze` and `flutter test test/reminders/`) on `feat/reminders/local-adhkar-reminders` and review PR for merge.
