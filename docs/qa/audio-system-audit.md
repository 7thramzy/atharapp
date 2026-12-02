# Athaar Audio System Audit

**Branch:** `agent/audio/playback-download-audit` (from `origin/main` `ae01a08`)  
**Scope:** Recitation player, offline downloads, private storage, playback controls, lifecycle, and file integrity (`lib/features/quran_study/**`, excluding TajweedFormer / `tasmi_*`).  
**Verification status:** Code-level audit and fixes implemented; local `flutter test` / `flutter analyze` not executed on this host (Flutter/Dart SDK not installed in this Windows environment); physical-device QA in `docs/qa/audio-device-test-plan.md` remains open.

---

## 1. Compliance & Rights Boundary (D-010 & `docs/CONTENT_SOURCES.md` §6)

- **No bundled audio:** `pubspec.yaml` bundles no MP3/recitation assets; app size stays decoupled from recitation audio.
- **Private storage:** `OfflineRecitationStore` (`lib/features/quran_study/data/offline_recitation_store_io.dart`) stores user-requested surah MP3s exclusively under `getApplicationSupportDirectory()/athaar_recitations/<edition>/surah-XXX.mp3`. There is no export/share action, cloud upload, or re-hosting.
- **Provider & attribution:** Uses `api.alquran.cloud/v1/edition` (verse-by-verse Arabic catalogue), `api.alquran.cloud/v1/ayah/{surah}:{ayah}/{edition}` (HTTPS `cdn.islamic.network` enforced in `QuranStudyRepository.getAyahAudioUri`), and `cdn.islamic.network/quran/audio-surah/{bitrate}/{edition}/{surah}.mp3`. `QuranStudyScreen` displays AlQuran Cloud / Islamic Network attribution and terms link.
- **EveryAyah:** Not used (remains `BLOCKED` per D-010).

---

## 2. Audit Findings & Fixes Applied

### 2.1 Offline Storage, Integrity & Resumability (`offline_recitation_store_io.dart`)

| Area | Finding before fix | Action taken |
|---|---|---|
| Edition path traversal | `_validatedEdition` allowed `.` and `..` because `^[a-zA-Z0-9._-]{1,80}$` matches `.` and `..`. | Explicitly rejected `.`, `..`, and `..` substrings in `_validatedEdition`. |
| Content-Type integrity | HTTP 200 HTML/JSON error pages were written as `.mp3` if non-empty. | Added `_validateAudioContentType` to reject non-audio MIME types (allows `audio/*`, `application/octet-stream`, `binary/octet-stream`, or omitted header). |
| Truncation integrity | Only checked `length == 0`; truncated streams could be marked complete. | Verified `totalLength == expectedTotalBytes` when `Content-Length` is provided; incomplete files are deleted and throw `FormatException`. |
| Resumable downloads | Always deleted `.part` and restarted from byte 0. | Added HTTP `Range: bytes=$existingBytes-` resume (`206 Partial Content` appends, `200 OK` overwrites, `416` resets `.part` and retries). Preserves `.part` on transient network interruption; deletes `.part` on format/filesystem/HTTP errors and on `deleteSurah` / `deleteAllForEdition`. |
| Offline reciter discovery | No way to list downloaded editions without network. | Added `downloadedEditions()` (and `hasPartialSurah()`), ignoring empty/partial-only directories. |

**Remaining storage/integrity gaps (future work):**
- **No MP3 frame/duration decoding check:** Integrity validates non-empty size, `Content-Type`, and `Content-Length` match, not MP3 frame decoding (cannot verify audio decodability in unit tests without a decoder).
- **Multi-bitrate resume edge case:** If a previous interrupted `.part` was from bitrate `X` and `X` later becomes unavailable, resuming at `Range` against bitrate `Y` could mix bitrates unless `.part` is keyed per bitrate or invalidated on bitrate change.
- **Storage quota / pre-flight free space:** No pre-download free-space check before `downloadWholeQuranAudio` (114 surahs); relies on OS `FileSystemException` cleanup.

### 2.2 Playback Controls: Resume, Repeat, Ayah Range, Speed (`quran_study_screen.dart`)

| Feature | Audit finding | Status / Fix |
|---|---|---|
| **Offline-first playback** | `_loadReciterCatalog()` failed completely when offline, leaving `_selectedReciter == null` and disabling both the main Play button and "Play offline surah" even when surahs were downloaded. | **Fixed:** Falls back to `_offlineStore.downloadedEditions()` when `getAudioEditions()` fails, enabling reciter selection and offline surah playback without network. |
| **Pause / Resume** | `AudioPlayer.pause()` / `AudioPlayer.play()` resumes in-memory position within the current screen session. | **Works in-session.** Position is **not** persisted across screen close or app restart (requires Drift table or state persistence if desired later). |
| **Repeat / Loop** | `_cycleLoopMode()` cycles `off -> one -> all`. `_playAyahRange()` silently overwrote `_loopMode = LoopMode.all` without `setState`. | **Fixed:** `_playAyahRange()` now respects `_loopMode` and updates `_isRangePlayback` via `setState`. Note: for single-track playback, `LoopMode.all` behaves like `LoopMode.one` in `just_audio`. |
| **Ayah Range** | `_playAyahRange(start, end)` resolves `getAyahAudioUri` sequentially over HTTP, did not check `mounted` inside the loop, and only works online (downloaded surah MP3s have no ayah timestamp index). | **Partially fixed:** Added `if (!mounted) return;` inside the loop so leaving the screen cancels remaining requests. Offline ayah-range playback remains unsupported without ayah-level files or timestamp metadata. |
| **Playback Speed** | `_setPlaybackSpeed` updated UI state before `await _audioPlayer.setSpeed(speed)` without error handling. | **Fixed:** Wrapped `setSpeed` in `try/catch` to roll back and surface `_audioError` on failure. |
| **Network Timeouts** | `QuranStudyRepository` HTTP calls had no `.timeout(...)`. | **Fixed:** Added 15s `_requestTimeout` to `getAudioEditions` and `getAyahAudioUri` in `quran_study_repository.dart`. |
| **Player Error Surfacing** | Runtime `playbackEventStream` errors were not subscribed to. | **Fixed:** Subscribed to `_audioPlayer.playbackEventStream` `onError` to surface errors in `_audioError` and clear `_loadingAudio`. |

### 2.3 Background & Screen-Lock Lifecycle

**Critical architectural gap (out of scope for this PR due to `pubspec.yaml` / `AndroidManifest.xml` / `Info.plist` freeze):**
1. **No background audio service:** `pubspec.yaml` includes `just_audio: ^0.10.6` and `just_audio_windows: ^0.2.4`, but **no** `just_audio_background`, `audio_service`, or `audio_session`.
2. **Android (`android/app/src/main/AndroidManifest.xml`):** Missing `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, and `AudioService` / `MediaButtonReceiver` declarations. Android will suspend or kill playback after screen lock/backgrounding and shows no lock-screen media notification.
3. **iOS (`ios/Runner/Info.plist`):** Missing `UIBackgroundModes` (`audio`). iOS suspends audio immediately when backgrounded or locked.
4. **Screen-scoped player:** `_audioPlayer` is created in `_QuranStudyScreenState.initState` and disposed in `dispose()`, so navigating back stops playback immediately.
5. **Audio focus & route changes:** Without `audio_session`, phone-call interruptions, ducking, and Bluetooth/headset disconnect (`becomingNoisy`) are not explicitly coordinated.

**Fix applied within allowed scope:** Added `WidgetsBindingObserver` to `_QuranStudyScreenState` to refresh offline surah state on `AppLifecycleState.resumed` and clean up `_playbackEventSubscription` on `dispose()`.

---

## 3. Recommended Next PRs (Outside Current File Ownership)

1. **Background playback & media session PR:** Add `just_audio_background` (or `audio_service`) + `audio_session`, update `AndroidManifest.xml` and `Info.plist`, and move `AudioPlayer` into a Riverpod-managed service so playback survives navigation and screen lock.
2. **CI & Physical-Device QA:** Run `flutter test test/quran_study/` in CI and execute `docs/qa/audio-device-test-plan.md` (`AUD-01`..`AUD-24`) on the physical Android/iOS device matrix.
