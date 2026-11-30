# Athaar audio and TajweedFormer physical-device QA plan

**Status:** automated adapter tests pending CI; physical-device QA NOT RUN.  
**Scope:** recitation playback, offline audio, TajweedFormer microphone inference and lifecycle.  
**Do not mark complete from mocked tests, emulator-only runs, or CI builds.**

## Test environment record

For each run, record device manufacturer/model and hardware revision, Android version/API level/security patch, Athaar commit/version and APK SHA-256, available storage, network state, Bluetooth device, test date, tester and evidence.

Minimum matrix:
1. One current Android phone representative of a common mid-range device.
2. One additional Android phone on a different API level/vendor.
3. iOS device testing only after a signed device build, App Attest and provisioning are configured.

## Existing recitation playback tests

| ID | Scenario | Procedure | Pass criteria |
|---|---|---|---|
| AUD-01 | Online ayah playback | Choose a reciter and play an ayah | Correct audio loads; clear loading/error state; no crash |
| AUD-02 | Controls | Pause, resume, seek, speed, repeat and stop | Player state and UI remain synchronized |
| AUD-03 | Download one surah | Download over stable Wi-Fi | File saved privately; progress/completion accurate |
| AUD-04 | Offline playback | Complete download, enable airplane mode, play | Audio decodes and plays fully without network |
| AUD-05 | Process restart | Force-stop/reopen offline and play downloaded surah | Download is rediscovered and plays after restart |
| AUD-06 | Interrupted download | Interrupt network, restore and retry | Partial file is not treated as complete; retry succeeds |
| AUD-07 | Empty/invalid response | Use controlled test response | Invalid payload rejected; no false downloaded state |
| AUD-08 | Missing edition/surah | Request unavailable recording | Clear unavailable message; no corrupt file |
| AUD-09 | Storage pressure | Test with low free storage | Graceful error; partial file cleaned |
| AUD-10 | Delete one surah | Delete current download | File removed and no longer listed |
| AUD-11 | Delete edition | Delete all files for reciter | Edition files and partials removed |
| AUD-12 | Background playback | Background app and lock screen | Playback and controls behave consistently |
| AUD-13 | Audio focus | Interrupt with call/other media/notification | Pause/duck/resume is stable |
| AUD-14 | Bluetooth | Connect/disconnect headset during playback | Route changes without crash |
| AUD-15 | App lifecycle | Rotate, background, resume, navigate away/back | No leaked player, stale UI or unexpected playback |
| AUD-16 | Network transition | Switch Wi-Fi/mobile/offline during online playback | Recoverable error; offline path works when file exists |
| AUD-17 | Long playback | Play a long surah to completion | No unexpected stop or repeat |
| AUD-18 | Data/privacy | Inspect requests during playback/download | Only required provider requests; no local notes/progress in payload |

## TajweedFormer integration tests

| ID | Scenario | Procedure | Pass criteria |
|---|---|---|---|
| TAS-01 | Missing app key | Build without QURANLAB_KEY and open tasmee | Engine remains unavailable with a clear setup message; no crash or network attempt |
| TAS-02 | First model download | With a valid development key and internet, tap prepare | SDK downloads and verifies its encrypted model; progress and errors are shown |
| TAS-03 | Offline after first download | Complete verified download, enable airplane mode and open a take | Model opens and inference runs while the install lease remains valid |
| TAS-04 | Lease refresh | Use an install that needs lease refresh while offline | Explain connection is needed; do not claim model corruption |
| TAS-05 | Microphone permission | Deny then grant microphone permission | SDK denial is shown clearly; after grant, recording starts |
| TAS-06 | Streaming recognition | Recite a short selected passage | UI displays the SDK's current decoded output as tentative recognition only |
| TAS-07 | Manual stop | Recite and press Stop before silence timeout | Session finishes and final decoded output is displayed |
| TAS-08 | Silence completion | Recite, then remain silent past configured timeout | SDK ends the take; final output is retrieved without duplicate finish |
| TAS-09 | Empty/unclear speech | Test silence and short/noisy speech | No positive correctness claim; show empty/uncertain output |
| TAS-10 | Background transition | Start a take and background the app | SDK ends the microphone take; UI recovers without a stuck recording state |
| TAS-11 | Audio interruption/route change | Receive an audio interruption or change input route | SDK events/errors are handled; no leaked session |
| TAS-12 | Sharing consent | Complete enough takes for the SDK's consent sheet to appear | Audio is not shared before an explicit learner choice; Not now/stop/delete choices remain available |
| TAS-13 | Analytics disclosure | Inspect network behavior and app disclosure | Anonymous SDK usage/error telemetry is disclosed; no audio/text is sent as telemetry |
| TAS-14 | Protected model storage | Inspect app files after model download | No plaintext model files are accessible or copied by Athaar |
| TAS-15 | Device resources | Measure startup, memory, battery and thermal behavior | Measurements are recorded on the minimum Android device matrix |

## Assessment limitations

- The SDK returns model outputs; it does not issue Tajweed or religious correctness verdicts.
- Do not diff chunk.decoded.text or token names directly against Quran ayah text.
- Do not invent thresholds, rule labels, phoneme alignment, or omission/substitution feedback.
- The currently served model may have no ayah reference data; Tajweed feedback/alignment stays disabled until official reference semantics, calibration and test vectors are available and reviewed.
- The SDK's model is encrypted and SDK-managed; never inspect, export, bundle, cache or redistribute model weights.
- Anonymous SDK analytics/error telemetry is always on. Audio sharing is governed by the SDK's explicit learner-consent sheet.

## Release gate

Do not describe the engine as device-verified until TAS-01 through TAS-15 pass on physical devices, failures are fixed and retested, evidence is attached to the release issue, the SDK key and signing configuration are valid, and the privacy policy and store data declarations disclose the SDK's always-on anonymous telemetry and optional learner-consented audio sharing, and all rights disclosures are reviewed.
