# Offline-only data and dual-platform launch contract

**Approved:** 2026-12-04  
**Target:** first public release of Athaar on Android and iOS together  
**Decision record:** D-019 in `docs/DECISIONS.md`

## Product contract

- No sign-up or sign-in for ordinary users, no anonymous account, no user profile, no cloud database for personal data, no cross-device sync, or cloud backup. Provisioned administrators authenticate separately.
- Drift + SQLite owns all user data and progress.
- Core Quran reading, local adhkar, bookmarks, notes, memorization history, points, settings, local reminders, and share-card generation work without network access.
- Local export/backup and restore are explicit user actions using files selected by the user.
- Optional reference/audio downloads may use the network only after a user action. They must disclose the provider, cache locally, show download state, and leave the app usable offline.
- No telemetry or user-activity upload is allowed by default. Any unavoidable third-party SDK collection must be removed or explicitly approved and disclosed before release.

## Notifications consequence

A device that is fully offline cannot receive a new remote administrator push. Online, opted-in devices can receive admin broadcasts through FCM topic subscription without creating user accounts. The release therefore uses:

1. OS-scheduled local reminders created by the user.
2. Reviewed admin announcements shipped in versioned app/content updates and displayed from local storage.

FCM topic broadcast is allowed as an optional network-dependent feature. Per-user token registration, anonymous Firebase identities, and server-side recipient databases remain excluded. Show an opt-in control and explain that broadcasts require internet.

## Migration work required

- Keep FCM initialization and topic subscription for explicitly opted-in admin broadcasts; do not initialize Firebase Auth for ordinary users or create Firestore recipient/device records.
- Remove anonymous sign-in and any remote user-data writes.
- Restore the admin-push route for provisioned administrators and keep broadcast-only targeting; never expose the admin console as an authorized sender to ordinary users.
- Preserve local notification scheduling and test Android/iOS permission flows.
- Remove stale notification preferences safely during migration without deleting unrelated Drift data.
- Audit all HTTP use: startup and core screens must not wait on the network; downloads must be explicit and cancellable.
- Audit speech/model downloads and audio providers for privacy, license, and offline-cache behavior.
- Verify no Firebase plugin initialization remains in Android/iOS native entry points or generated platform configuration.

## Android + iOS release gates

- Exact-head CI: formatting, static analysis, unit/widget/database tests, Android build, iOS simulator build.
- Physical-device tests on at least one supported Android device and one supported iPhone/iPad: clean install, upgrade preserving local DB, offline first launch, local notifications, background audio, storage/download cancellation, backup/restore, share sheet, and permission denial/recovery.
- Production signing configured separately for Android and Apple; debug-signed artifacts are test-only.
- App Store / Play Store privacy disclosures accurately describe any explicitly initiated third-party downloads and local microphone/audio processing.
- No store submission until content rights, accessibility, support details, and device QA are signed off.

## Acceptance test principles

- A fresh offline install reaches the home screen without waiting for an HTTP request.
- All locally bundled Quran/adhkar content is available offline.
- Reading progress, notes, bookmarks, counters, achievements, and preferences persist across process restart with networking disabled.
- No account or network is required to restore a user-selected local backup.
- No network call contains personal reading, memorization, adhkar, or tasmi activity.
- A remote admin message is never described as delivered to a device that has no network; local announcements are only shown after the corresponding content update is installed.

## Current limitations

This document records the offline-first user-data boundary. Optional FCM topic broadcasts remain network-dependent and separate from personal data. Validate the restored push path on physical Android and iOS devices before release.
