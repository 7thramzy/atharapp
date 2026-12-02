# Integration, UI, Settings, About & Admin Notifications — Handoff

**Branch:** `feat/integration/router-settings-about-admin-notifications`  
**Base:** `origin/main` (`57cccd0`) + stacked dependency merges from PR #71 (`d457b5c`), PR #73 (`da51c1c`), PR #76 (`7640290`)  
**Role:** Integration Lead

## Dependency & File-Ownership Resolution

- **PR #71 (`feat/backup/local-user-data-backup`, `d457b5c`):** Open dependency merged into #81 (`BackupRestoreScreen`, `LocalBackupService`).
- **PR #73 (`feat/content/distribution-manifest-policy`, `da51c1c`):** Open dependency merged into #81 (`kAthaarContentResources`, `ContentDistributionClass`).
- **PR #76 (`feat/reminders/local-adhkar-reminders`, `7640290`):** Open dependency merged into #81 (`LocalRemindersRepository`, `LocalRemindersScreen`, `AthaarNotifications` weekday support).
- **PR #77 (`lib/features/mvp/presentation/mvp_screens.dart`):** Reverted `mvp_screens.dart` back to `origin/main` so PR #81 has **zero overlap** with PR #77.
- **PR #79 (`.github/workflows/flutter-ci.yml`):** Untouched by PR #81 (**zero overlap**).
- **PR #80 (`lib/main.dart`, `pubspec.yaml` audio bootstrap):** `pubspec.yaml` is untouched; `lib/main.dart` only adds post-frame `_rescheduleLocalReminders` inside `addPostFrameCallback`, preserving clean merge compatibility with PR #80's top-of-`main()` `JustAudioBackground.init`/`AudioSession` bootstrap.

## Integration & Admin Notifications Changes

- `lib/app/router/app_router.dart`: Wired `/reminders` (`LocalRemindersScreen`) and `/settings/backup` (`BackupRestoreScreen`).
- `lib/features/settings/presentation/settings_screen.dart`: Wired local adhkar/wird reminders and backup/restore entries while preserving existing accessibility (`Icons.arrow_back_rounded`, `backButtonTooltip`) and download notice invariants.
- `lib/features/settings/presentation/about_screen.dart`: Consumes `kAthaarContentResources` to display explicit distribution badges (`bundledOffline`, `userDownloadedOffline`, `onlineWithLocalCache`, `blocked`), versions, licenses, SHA-256, attribution, and limitations.
- `lib/features/notifications/presentation/notifications_screen.dart` & `lib/main.dart`: Replaced duplicate `4101`/`4102` toggles with `LocalRemindersRepository` integration and post-frame `rescheduleEnabled()` on supported platforms.
- `lib/features/notifications/presentation/admin_notifications_screen.dart`, `firestore.rules`, `worker/notifications/dispatch.mjs`, `worker/notifications/campaign_schedule.mjs`, `worker/notifications/campaign_schedule.test.mjs`: Added `AdminNotificationsGateway`, live preview, draft saving/editing/publishing, future `scheduledFor` scheduling, status filtering, FCM count/error breakdown, cancellation of queued/scheduled campaigns, and fail-closed role enforcement (`admin` / `notification_manager`).
- **Tests:**
  - `test/app/athaar_app_test.dart`: Added integrated router + Settings -> Reminders/Backup/Notifications/About navigation test (executed by CI `Widget tests`).
  - `test/core/notifications/admin_notifications_screen_test.dart`: Added admin panel auth/preview/draft/schedule/cancel/error-code tests (executed by CI `Notification authorization tests`).
  - `worker/notifications/campaign_schedule.test.mjs`: Node unit tests for queued/scheduled/draft/cancelled dispatch gating and audience validation.

## Validation

- `node --check worker/notifications/dispatch.mjs`: **passed** (exit code 0).
- `node --test worker/notifications/campaign_schedule.test.mjs`: **passed** (4/4 tests passed).
- `flutter analyze --fatal-infos` and `flutter test`: executed in GitHub Actions `Flutter CI` on PR #81 HEAD.
- Firebase Local Emulator Suite & physical-device QA (Android/iOS reboot receivers, TalkBack/VoiceOver, live FCM delivery): **Not run locally** (Java/Flutter SDK absent on Windows host).
