# Athaar Offline-First & Drift Migration Audit

**Branch:** `agent/qa/offline-first-audit`  
**Base commit:** `ae01a081b2ea65308d19170b885aace6864ee123` (`origin/main`)  
**Scope:** `lib/main.dart`, `lib/app/`, `lib/core/database/`, `lib/core/firebase/`, `lib/core/notifications/`, and `lib/features/` (`home`, `quran`, `adhkar`, `mvp`, `settings`, `quran_study`, `notifications`, `sharing`).

---

## 1. Executive Summary

Athaar adheres well to **D-003 (Drift as the single local database)** and core offline-first principles: all core Quran reading, adhkar tracking, memorization, personal impact, local notifications, and ayah sharing work without a network connection or user account.

However, static inspection of startup, reopen lifecycle, network handling, and Drift migrations uncovered **three notable defects** and **one test-coverage gap**:

| Severity | Finding | Location | Status |
|---|---|---|---|
| **High** | `AppDatabase.initializeDefaults()` uses `insertOnConflictUpdate` for `LocalSettings`, **overwriting** saved `locale` and `themeMode` back to `'ar'` / `'system'` on every app reopen. | `lib/core/database/app_database.dart` | **Fixed** on this branch (`InsertMode.insertOrIgnore` / existence check) + regression test added. |
| **High** | `main()` awaits an 8-second HTTP request to `https://opendua.org/v0.0.4/catalogue.json` **before `runApp()`** whenever `opendua_version` is not yet stored (e.g., offline first launch or slow/captive-portal networks). | `lib/main.dart` | **Fixed** on this branch (moved OpenDua sync to post-`runApp()` background task; bundled `seed-v1.json` remains synchronous). |
| **Medium** | `QuranStudyRepository` HTTP calls (`getTranslations`, `getTranslation`, `getTafsir`, `getAudioEditions`, `getAyahAudioUri`) have **no `.timeout(...)`**, which can leave study cards spinning until OS TCP timeout on stalled networks. | `lib/features/quran_study/data/quran_study_repository.dart` | Documented (left untouched to avoid overlap with `@audio-team`; local ayah text & offline audio still work). |
| **Medium** | No Drift migration tests existed for `v1 -> v3` or `v2 -> v3` upgrades with pre-existing user data. | `test/core/database/` | **Added** `test/core/database/app_database_migration_test.dart`. |

---

## 2. Screen & Service Offline Matrix

| Screen / Service | Route / File | Offline Capability | First-Launch Offline | Reopen Persistence | Network Dependencies & Failure Behavior |
|---|---|---|---|---|---|
| **Bootstrap** | `lib/main.dart` | Core DB + Quran + Adhkar seed work offline | Imports `tanzil-uthmani-v1.1.json` & `seed-v1.json` into Drift; Firebase/Push fail gracefully | Restores `locale`, `themeMode`, `opendua_version` | **Before fix:** blocked `runApp()` up to 8s fetching OpenDua if not cached. **After fix:** OpenDua sync runs asynchronously after `runApp()`. |
| **HomeScreen** | `/` (`lib/features/home/presentation/home_screen.dart`) | **100% Offline** | Renders immediately | Stateless navigation hub | None. |
| **QuranScreen** | `/quran` (`lib/features/mvp/presentation/mvp_screens.dart`) | **100% Offline** | Lists 114 surahs & searches `normalized_text` from Drift | Reads `reading_positions` | None (external Tanzil link is display-only `SelectableText`). |
| **HafsMushafScreen** | `/quran/mushaf` (`lib/features/quran/presentation/hafs_mushaf_screen.dart`) | **100% Offline** | Renders 604-page Mushaf via `qcf_quran_plus` assets | Restores & saves `reading_positions` (`hafs_mushaf`) | None. |
| **DownloadedQuranReaderScreen** | `/quran/text/:surah` (`lib/features/quran/presentation/downloaded_quran_reader_screen.dart`) | **100% Offline** | Displays Uthmani text from Drift | Persists `reading_positions`, `quran_bookmarks`, `quran_notes` | None. |
| **AdhkarLibraryScreen** | `/adhkar` (`lib/features/adhkar/presentation/adhkar_library_screen.dart`) | **100% Offline** | Shows bundled `seed-v1.json` items | Persists daily `adhkar_progress`, favorites, personal items | Optional OpenDua catalogue sync happens in background when online. |
| **MemorizationScreen** | `/memorization` (`lib/features/mvp/presentation/mvp_screens.dart`) | **100% Offline** | Works immediately with local surahs | Persists `memorization_progress`, `memorization_sessions`, `activity_events` | None. |
| **PersonalImpactScreen** | `/impact` (`lib/features/mvp/presentation/mvp_screens.dart`) | **100% Offline** | Shows empty/zero counters cleanly | Aggregates local Drift tables | None. |
| **SettingsScreen** | `/settings` (`lib/features/settings/presentation/settings_screen.dart`) | **100% Offline** | Defaults to `ar` / `system` | **Before fix:** `initializeDefaults()` reset `locale` & `themeMode` on reopen. **After fix:** preserved across reopens. | `_AdminNotificationsEntry` checks `FirebaseAuth.instance.currentUser` inside `try/catch` (fails closed offline). |
| **AboutScreen** | `/about` (`lib/features/settings/presentation/about_screen.dart`) | **100% Offline** | All attributions readable offline | Static | `url_launcher` shows snackbar if external link cannot open. |
| **NotificationsScreen** | `/notifications` (`lib/features/notifications/presentation/notifications_screen.dart`) | **Local reminders 100% Offline** | Local permission fallback when Firebase unavailable | Persists `notifications.preferences.v1` in `app_metadata` | Admin broadcast toggle returns `PushBroadcastUpdateStatus.unavailable` with clear Arabic message when offline. |
| **AdminNotificationsScreen** | `/admin/notifications` (`lib/features/notifications/presentation/admin_notifications_screen.dart`) | **Online-only** (admin console) | Shows configuration/network error state | N/A | Firebase Auth + Firestore; guarded by `try/catch`, does not affect core user flows. |
| **AyahShareScreen** | `/share-ayah/:surah/:ayah` (`lib/features/sharing/presentation/ayah_share_screen.dart`) | **100% Offline** | Reads ayah from Drift; records reading event | Persists `activity_events` | None (OS share sheet is local). |
| **QuranStudyScreen** | `/quran/study/:surah/:ayah` (`lib/features/quran_study/presentation/quran_study_screen.dart`) | **Hybrid** | Local ayah text loads offline; online tafsir/translations/reciters show per-card error states | Downloaded surah MP3s persist in app-private storage (`OfflineRecitationStore`) | `QuranStudyRepository` fetches tafsir (`cdn.jsdelivr.net`), translations (`quranenc.com`), reciters (`api.alquran.cloud`), audio (`cdn.islamic.network`) without `.timeout(...)`. |
| **TasmiScreen** | Child of `QuranStudyScreen` (`lib/features/quran_study/presentation/tasmi_screen.dart`) | **Hybrid** | Local ayahs load offline; requires one-time model download (`huggingface.co`) | Model files verified by SHA-256 and cached in app support dir | Recordings stay on-device and are deleted on dispose. |

---

## 3. First-Launch & Reopen Lifecycle Findings

1. **Settings Reset Bug on Reopen (Fixed):**
   - `main()` calls `await database.initializeDefaults()` before `await database.getLocalSettings()`.
   - Previously, `initializeDefaults()` executed `into(localSettings).insertOnConflictUpdate(...)` with `locale: 'ar'` and `themeMode: 'system'`.
   - Any user who changed language or theme lost those preferences on the next app launch.
   - `readingPositions` in the same method already guarded against overwriting (`if (existingPosition == null)`). `localSettings` now uses the same guard (`if (existingSettings == null)`).

2. **First-Launch Offline Startup Delay (Fixed):**
   - `_ensureBundledAdhkar(database)` awaited `http.get('https://opendua.org/v0.0.4/catalogue.json').timeout(const Duration(seconds: 8))` before `runApp()`.
   - On first launch with a slow or captive-portal network, the app stalled before rendering the UI.
   - Moving the network fetch to an unawaited post-frame/post-`runApp()` helper keeps startup instant while still importing OpenDua when connectivity is available.

3. **First-Launch Notification Permission:**
   - `handleFirstLaunchNotificationPermission` in `lib/main.dart` falls back to `AthaarNotifications.requestPermission()` when `AthaarPushNotifications.isReady` is `false` (offline / unconfigured Firebase) and records `notifications.startupPermissionHandled.v1 = 'true'` in `app_metadata` so the user is never re-prompted on subsequent launches.

---

## 4. Drift Schema & Migration Audit (`app_database.dart`)

- **Current `schemaVersion`:** `3`
- **Drift-declared tables:** `LocalSettings`, `ReadingPositions`, `AppMetadata`.
- **SQL-managed feature tables:**
  - Added in `v2` (`_createFeatureTables`): `quran_content_manifest`, `quran_surahs`, `quran_ayahs`, `quran_bookmarks`, `quran_notes`, `adhkar_categories`, `adhkar_items`, `adhkar_progress`, `memorization_progress`, `memorization_sessions`, plus `v3` engagement tables.
  - Added in `v3` (`_createEngagementTables`): `adhkar_item_metadata`, `activity_events`.
- **Foreign keys:** `PRAGMA foreign_keys = ON` is enabled in `beforeOpen`.
- **Upgrade safety:**
  - `onUpgrade` runs `if (from < 2) await _createFeatureTables();` and `if (from < 3) await _createEngagementTables();`.
  - All `CREATE TABLE` statements use `IF NOT EXISTS`, making `v1 -> v3` upgrades idempotent even though `_createFeatureTables()` also calls `_createEngagementTables()`.
  - No destructive `DROP TABLE` or column-altering statements exist; existing user rows in `local_settings`, `reading_positions`, `app_metadata`, `quran_bookmarks`, `quran_notes`, `adhkar_progress`, and `memorization_progress` are preserved.

---

## 5. Recommendations for Future Work

1. Add a default HTTP timeout (e.g. `const Duration(seconds: 12)`) in `QuranStudyRepository` so stalled networks fail cleanly into the existing per-card error UI.
2. Consider caching the last-fetched QuranEnc translation catalogue and AlQuran Cloud reciter list in `app_metadata` or a dedicated Drift table so `QuranStudyScreen` can list downloaded reciters even when offline.
3. Run `flutter test test/core/database/ test/offline/` in CI (Linux/macOS/Windows with Flutter SDK installed), as the local Windows audit environment did not have the `flutter` CLI installed.

---

## Superseding decision — 2026-12-04

The previous audit describes the former Firebase Auth/Firestore/FCM implementation. It is superseded for the first public release by decision D-019: Android and iOS together, no accounts or anonymous identities, no Firestore user data, no FCM registration, no cloud sync, and no cloud backup. Local reminders remain on-device. Reviewed admin announcements are bundled as versioned app content. This historical audit must not be used as evidence that remote push remains an approved feature.


## Reader migration update — 2026-12-10

The earlier audit's QCF page-renderer reference is historical. The current Hafs reader loads the bundled Tanzil Uthmani v1.1 JSON and Amiri Quran font locally, uses Tanzil's existing pageNumber metadata for logical navigation groups, and persists the selected ayah through Drift. No reader operation requires a network call or account. FCM/admin notifications remain independent and unchanged.
