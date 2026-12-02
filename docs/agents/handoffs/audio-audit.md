# Handoff: Audio Playback & Download Audit (`@audio-team`)

- **Branch:** `agent/audio/playback-download-audit` (branched from `origin/main` `ae01a08`)
- **Audit report:** `docs/qa/audio-system-audit.md`

## Changed Paths

- `lib/features/quran_study/data/offline_recitation_store_io.dart`
  - Rejected `.`, `..`, and `..` substrings in `_validatedEdition`.
  - Added `_validateAudioContentType` and `Content-Length` completeness verification.
  - Added HTTP `Range` resumable download support (`206` append, `200` overwrite, `416` reset & retry) with `.part` cleanup on format/filesystem/HTTP errors and `deleteSurah`/`deleteAllForEdition`.
  - Added `downloadedEditions()` and `hasPartialSurah()`.
- `lib/features/quran_study/data/offline_recitation_store_stub.dart`
  - Added matching `downloadedEditions()` and `hasPartialSurah()` stubs.
- `lib/features/quran_study/data/quran_study_repository.dart`
  - Added 15s `_requestTimeout` on `getAudioEditions()` and `getAyahAudioUri()`.
- `lib/features/quran_study/presentation/quran_study_screen.dart`
  - Added offline reciter fallback via `_offlineStore.downloadedEditions()` when `getAudioEditions()` fails so downloaded surahs remain selectable and playable offline.
  - Added `WidgetsBindingObserver` and `playbackEventStream` error listener.
  - Fixed `_downloadCurrentSurah()` progress reset, `_playAyahRange()` `mounted` check + `_loopMode` respect, and `_setPlaybackSpeed()` error handling.
- `test/quran_study/offline_recitation_store_test.dart`
  - Added tests for `.`/`..` edition rejection, non-audio `Content-Type` rejection, truncated `Content-Length` rejection, `206` Range resume, `416` reset, and `downloadedEditions()`.
- `docs/qa/audio-system-audit.md`
  - Full audit report covering player, downloads, private storage, controls, integrity, and background/screen-lock lifecycle gaps.
- `docs/agents/handoffs/audio-audit.md`
  - This handoff file.

## Validation

- **Implemented:** All code changes, unit tests, audit doc, and handoff doc above.
- **Not executed locally:** `flutter` / `dart` CLI is not installed on this Windows host (`C:\flutter\bin\flutter.bat` absent), so `flutter analyze` and `flutter test test/quran_study/` were not run locally and must run in CI.
- **Not run:** Physical-device QA (`docs/qa/audio-device-test-plan.md` `AUD-01`..`AUD-24`).

## Known Gaps & Next Actions

1. **Background / screen-lock playback:** Requires a dedicated PR touching `pubspec.yaml`, `AndroidManifest.xml`, and `Info.plist` (forbidden in this task) to add `just_audio_background` / `audio_service` + `audio_session` and lift `AudioPlayer` out of `QuranStudyScreen` state.
2. **Offline ayah-range playback:** `OfflineRecitationStore` stores whole-surah MP3s without ayah timestamp metadata; ayah-range playback remains online-only.
3. **Run CI & device matrix:** Trigger `flutter analyze` and `flutter test test/quran_study/offline_recitation_store_test.dart` in CI, then complete `docs/qa/audio-device-test-plan.md` on physical devices.
