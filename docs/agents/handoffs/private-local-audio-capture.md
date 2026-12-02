# Handoff: private local audio capture

**Branch:** `agent/audio/local-recording-main-rebased`
**Scope:** Explicit user-initiated, temporary microphone recording with local playback and deletion.

## Privacy and lifecycle contract

- The feature requests microphone permission only after the user taps Start.
- Recording is stored as a mono 16 kHz WAV file in a feature-owned temporary cache directory.
- No upload, cloud storage, transcription, streaming, permanent recording history, or automated assessment is implemented by this feature.
- Leaving the feature/provider lifecycle cancels an active recording and best-effort deletes its temporary file.
- Stale feature-owned capture files are cleaned on entry; unrelated files in the system temporary directory are preserved.
- Deletion is restricted to the feature-owned directory and filename namespace.
- App backgrounding stops an active capture/playback session; a delayed permission result must not start recording after the app leaves the foreground.

## Integration

- The main branch already includes the `record` plugin, Android `RECORD_AUDIO` permission, and iOS `NSMicrophoneUsageDescription`; this rebase preserves the current versions and permission copy.
- Adds an explicit home shortcut and GoRouter route.
- Adds Arabic and English ARB entries plus generated localization accessors.
- Adds controller, screen, temporary-file tests to the main CI quality suite.

## Validation gates

- Run `flutter test test/features/audio_capture` on the exact PR head.
- Run full Flutter CI and Android/iOS builds.
- Verify microphone permission is requested only on user action, denial is handled, and temporary files are deleted on screen exit/provider disposal.
- Physical-device QA must confirm permission prompts, foreground/background behavior, playback, and cleanup on Android and iOS.
