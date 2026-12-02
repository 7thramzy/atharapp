# Athaar physical-device audio QA plan

**Status:** AUTOMATED MOCKS EXIST; PHYSICAL-DEVICE QA NOT RUN — requires physical Android devices  
**Scope:** online ayah playback, private offline surah download/playback, lifecycle and audio routing  
**Do not mark complete from mocked tests, emulator-only runs, or CI builds.**

## Test environment record

For each run, record device manufacturer/model and hardware revision, Android version/API level/security patch, Athaar commit/version and APK SHA-256, audio edition identifier and reciter name, available storage, network state, Bluetooth device, test date, tester, results and evidence.

Minimum matrix:
1. One current Android phone representative of a common mid-range device.
2. One additional Android phone on a different API level/vendor.
3. iOS device testing only after a signed device build exists; iOS Simulator does not satisfy this matrix.

## Test cases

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
| AUD-14 | Bluetooth | Connect/disconnect headset during playback | Route changes without crash or stuck state |
| AUD-15 | Route changes | Switch speaker/wired/Bluetooth | Playback remains controlled |
| AUD-16 | App lifecycle | Rotate, background, resume, navigate away/back | No leaked player, stale UI or unexpected playback |
| AUD-17 | Network transition | Switch Wi-Fi/mobile/offline during online playback | Recoverable error; offline path works when file exists |
| AUD-18 | Long playback | Play a long surah to completion | No unexpected stop or repeat |
| AUD-19 | Data/privacy | Inspect requests during playback/download | Only required provider requests; no local notes/progress in payload |
| AUD-20 | Storage audit | Inspect storage before/after delete/uninstall | Files remain app-private and deletion behavior matches notice |

## Existing automated coverage

Current store unit tests use a mocked HTTP client and temporary directory. They verify bitrate fallback, successful non-empty save, empty response rejection, edition/surah validation, listing and deletion. They do not validate actual MP3 decoding, Android media-session integration, audio focus, Bluetooth, background service behavior or device storage constraints.

## Release gate

The feature must not be described as fully device-verified until all mandatory cases pass on the minimum device matrix, failures are fixed and retested, evidence is attached to the release issue, and rights/reciter attribution are rechecked.


## Additional reciter and automatic tasmee cases

| ID | Scenario | Procedure | Pass criteria |
|---|---|---|---|
| AUD-21 | Arabic reciter catalogue | Load the live Arabic verse-by-verse catalogue; inspect every returned edition identifier and display name | No duplicate/empty identifiers; names are readable; unavailable editions show a recoverable message |
| AUD-22 | Reciter playback matrix | Play a short ayah with each reciter shown in the picker, including the first, middle and last catalogue entries | Every selectable reciter returns decodable audio or is clearly marked unavailable; no app crash |
| AUD-23 | Reciter-specific offline file | Download the same short surah for each tested reciter | Each file is stored under its own edition folder and appears only for that reciter |
| AUD-24 | Reciter offline restart | Force-stop, enable airplane mode, reopen and play each tested downloaded surah | The correct reciter's file is discovered and plays without a network request |
| TAS-01 | Model first download | With internet, install the pinned model and tokens from the in-app tasmee screen | Both files pass pinned SHA-256 checks; progress and errors are accurate |
| TAS-02 | Model works offline | After a successful first download, enable airplane mode and initialize the engine | Model loads and recognizes without network access |
| TAS-03 | Microphone permission | Deny and then grant microphone permission | Denial is explained; after permission is granted recording starts normally |
| TAS-04 | Local recording and cleanup | Record a selected passage, stop and inspect temporary storage | Recognition runs locally; temporary WAV is deleted after success and failure |
| TAS-05 | Text alignment | Recite a known passage with a deliberate omission, substitution and repeated phrase | Alignment shows tentative text differences without claiming Tajweed/correctness judgement |
| TAS-06 | Uncertain result | Test silence, very short audio and noisy speech | Engine returns a retry/uncertain state rather than a positive match |
| TAS-07 | Privacy | Monitor network requests while recording and transcribing after model installation | No recording or transcript is uploaded |
| TAS-08 | Device performance | Measure model initialization, decode time, peak memory, battery and thermal behavior | Measurements are recorded on the minimum device matrix; no unsupported accuracy claims |

| AUD-25 | Media notification and navigation | Start ayah/surah playback, leave QuranStudyScreen, lock the device, then use OS media controls | Playback continues after navigation; lock-screen/notification shows the selected reciter and surah/ayah title; play/pause/seek controls update the same app-scoped player |
| AUD-26 | Audio interruptions and noisy route | Play audio, receive a phone/system interruption, then unplug the headset while playing | Playback pauses on interruption and on headset removal; it does not unexpectedly resume after interruption; no stuck or duplicate player |
| AUD-27 | Background playback after offline start | Download a surah, force-stop, enable airplane mode, relaunch, play the downloaded file, navigate away and lock the device | Local playback remains available without a network request and background controls remain attached to the same playback session |
| AUD-28 | Cancel and resume a download | Start downloading a long surah, cancel while bytes are arriving, then retry while online | The request stops promptly; the partial file is not listed as downloaded; retry requests the recorded bitrate/range and produces one playable complete file without duplicated bytes |

Tasmee is an experimental text-recognition aid. Its model card's published metrics are not Athaar measurements. It does not evaluate tajweed, makharij, vowel accuracy, or religious correctness. Keep the feature labelled as approximate text comparison until the device matrix and qualified human review are complete.
