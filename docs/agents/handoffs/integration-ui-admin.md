# Integration, UI, Settings, About & Admin Notifications — Handoff

**Branch:** `feat/integration/router-settings-about-admin-notifications`  
**Base:** `origin/main` (`57cccd0`) + stacked updates from PR #71 (`d457b5c`), PR #73 (`da51c1c`), PR #76 (`7640290`)  
**Role:** Senior Flutter Engineer & Integration Lead

## Summary of Changes

1. **Updated Existing Branches (no duplicate PRs created):**
   - **PR #71 (`feat/backup/local-user-data-backup`, `d457b5c`):** Synced with `main`, aligned `BackupRestoreScreen` with `AthaarPageBody`/`AthaarSectionCard`/`AthaarMessageCard`, guarded clipboard/share calls, and added `test/backup/backup_restore_screen_test.dart`.
   - **PR #73 (`feat/content/distribution-manifest-policy`, `da51c1c`):** Marked `cairo-ui-font` accurately as `blocked` / unbundled until exact TTF binaries and SIL OFL 1.1 notice are added to `pubspec.yaml`.
   - **PR #76 (`feat/reminders/local-adhkar-reminders`, `7640290`):** Added weekday selection (`daysOfWeek` + `FilterChip` UI), weekday slot scheduling (`DateTimeComponents.dayOfWeekAndTime` via `AthaarNotifications`), slot cleanup (`0..7`), and platform reboot-reschedule reporting + tests.

2. **Router, Settings, About, Notifications & UI Integration:**
   - `lib/app/router/app_router.dart`: Wired `/reminders` (`LocalRemindersScreen`) and `/settings/backup` (`BackupRestoreScreen`).
   - `lib/features/settings/presentation/settings_screen.dart`: Added tiles for local adhkar/wird reminders (`/reminders`) and local backup/restore (`/settings/backup`), preserving accessibility (`backButtonTooltip`, `Icons.arrow_back_rounded`) and download notice invariants.
   - `lib/features/settings/presentation/about_screen.dart`: Rendered all resources from `kAthaarContentResources` with explicit `ContentDistributionClass` badges (`مضمّن دون إنترنت`, `تنزيل يطلبه المستخدم`, `عبر الإنترنت مع حفظ مؤقت`, `محجوب للتوزيع العام`), licenses, SHA-256, attribution, and limitations.
   - `lib/features/notifications/presentation/notifications_screen.dart`: Replaced duplicate hardcoded morning/evening reminder toggles with a live summary and navigation link to `LocalRemindersScreen` (`/reminders`) while retaining optional admin broadcast opt-in and legacy `4101`/`4102` cleanup.
   - `lib/main.dart`: Calls `LocalRemindersRepository.rescheduleEnabled()` post-frame on supported platforms.
   - `lib/features/mvp/presentation/mvp_screens.dart`: Fixed directional chevrons (`TextDirection.rtl`/`ltr`) and loading/error/retry states in `QuranScreen`, and removed the orphaned unused `AdhkarScreen` class.

3. **Admin Notifications Lifecycle & Security:**
   - `lib/features/notifications/presentation/admin_notifications_screen.dart`: Added injectable `AdminNotificationsGateway`, live notification preview (`معاينة الإشعار`), draft saving/editing/publishing (`مسودة`), scheduled delivery (`مجدول` with future-time validation), status filtering, delivery breakdown (`targetCount`, `acceptedByFcm`, `failedAtFcm`, `errorCode`), and fail-closed admin/notification_manager claim verification.
   - `firestore.rules` & `worker/notifications/dispatch.mjs`: Added server-side validation for `draft`, `scheduled` (`scheduledFor > request.time`), and `queued` campaigns, plus scheduled due-campaign dispatch using the existing `status + createdAt` composite index.

## Validation

- `node --check worker/notifications/dispatch.mjs`: **passed** (exit code 0).
- `flutter analyze` / `flutter test`: **Not run locally** (`flutter`/`dart` SDK is not installed on this Windows host); queued for GitHub Actions `Flutter CI` on PRs #71, #73, #76, and this integration PR.
- Physical-device verification (Android/iOS reboot receivers, live Firebase Auth/Firestore rules emulator, TalkBack/VoiceOver): **Not run**.
