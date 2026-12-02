# Handoff: Background recitation playback and offline download hardening

**Branch:** `agent/audio/background-playback-offline-hardening`
**Base:** latest `main` at implementation start (`57cccd02dab7aba6ee568706f275d04912032541`)
**Scope:** App-scoped Quran player, Android/iOS media session setup, offline surah download resume safety.

## Implemented

- Added `just_audio_background`, `audio_service`, and `audio_session` dependencies.
- Initialized a background media channel and speech-oriented audio session on Android/iOS only.
- Moved the Quran `AudioPlayer` into a non-auto-dispose Riverpod provider so navigating away from the study screen no longer disposes the player.
- The offline recitation store and HTTP client now live in the root Riverpod container. Leaving `QuranStudyScreen` no longer closes an in-flight download; the client closes when the app-level provider container is disposed.
- Added `MediaItem` metadata to streamed ayah, ayah-range, and locally downloaded surah sources.
- Added Android wake-lock/foreground-media permissions, AudioService/MediaButton declarations, and changed the existing custom MainActivity to extend `AudioServiceActivity` while preserving its notification-settings method channel.
- Added iOS `UIBackgroundModes = audio`.
- Player provider pauses playback when the system reports an interruption or a headset route becomes noisy. It intentionally does not auto-resume after an interruption.
- Resumable MP3 partials now keep a sibling `.part.meta` file identifying the bitrate URL. A retry prioritizes the recorded bitrate, legacy partials without metadata are discarded, and different bitrates cannot be concatenated.
- Added 30-second timeouts for response headers and streamed chunks. A transient stream timeout retains the partial and bitrate metadata so the next user retry can resume.
- Added user cancellation for a single-surah or full-Quran download using an abortable HTTP request. Cancellation retains the `.part` file and bitrate sidecar for a later retry; incomplete files are not listed as downloaded. Regression tests cover cancellation before request start and during a streamed response, including preservation of the resumable partial and bitrate metadata.
- Added tests for legacy partial invalidation and resuming the exact saved bitrate.

## Direct audio dependencies and licenses

| Package | Locked version | License | Purpose |
|---|---:|---|---|
| `just_audio_background` | `0.0.1-beta.17` | MIT | Media notification, lock-screen and headset remote controls for the app-scoped player |
| `audio_service` | `0.18.19` | MIT | Media session/service implementation used by the background integration |
| `audio_session` | `0.2.4` | MIT | OS audio focus, interruptions and route events |
| `http` | `1.6.0` | BSD-3-Clause | HTTPS recitation downloads and abortable HTTP requests |

The exact locked versions are recorded in `pubspec.lock`. Preserve each package's upstream license/notice in the application's third-party notices before public distribution. These package code licenses do not grant any additional rights to recitation recordings.

## Preserved boundaries

- Existing Sherpa-ONNX engine remains in place. No model or inference engine was replaced.
- PR #43 (TajweedFormer V4) was inspected but not adopted: its branch is 22 commits behind and 31 ahead of current main and includes unrelated Quran asset, database, notification, sharing, and About-screen changes. It also needs owner-provisioned SDK credentials and physical-device validation.
- Audio remains user-initiated. No MP3s are bundled in the app, repository, or installer. Downloaded recordings remain app-private and are not exported, shared, re-hosted, uploaded, or used for model training.
- Downloaded audio consists of full-surah MP3s. No verified per-ayah timestamps or word-alignment timing source is currently available; offline ayah-range seeking and synchronized word highlighting are therefore not implemented by guessing.
- Existing online ayah-range playback remains a playlist of ayah streams. Offline full-surah playback remains local after a successful download.

## Validation status

- New cancellation and provider-lifecycle tests are included; exact-head Flutter CI is pending and remains the source of truth for their execution.
- Flutter format/analyze/tests and Android/iOS/Windows builds must be verified by GitHub Actions on this branch.
- Background playback, lock-screen metadata/controls, phone-call interruptions, Bluetooth route changes, force-stop/restart, offline playback, and real MP3 decoding require the physical-device matrix in `docs/qa/audio-device-test-plan.md`.
- Resumed HTTP `206` responses must report a numeric complete length and the requested open-ended range must reach the final byte; `Content-Range` totals of `*` or premature range endings are rejected and never exposed as completed offline audio.
- The store still verifies HTTP status, content type, range coherence, and byte counts when supplied by the server. It does not yet decode MP3 frames or guarantee a server response with no Content-Length is a complete playable MP3.
- No device-level accuracy, latency, memory, battery, or thermal claims are made for Sherpa/Tasmi.


## Revalidation after main integration

- The PR is being revalidated against the current `main` after the backup, notification, adhkar, sharing, and tafsir integrations.
- The earlier successful CI run predates those main-branch integrations; do not treat it as validation of the combined merge result.
- Run the full PR workflow on this exact branch head before merging. Re-check the Quran source acquisition and generated-source diff, and retain the physical-device QA gates above.
