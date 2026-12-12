# PR #101 — Near-live word-by-word Tasmi

## Scope boundary

This change is limited to near-live word-by-word recitation tracking. It does not add Drift tables, mistake history, spaced repetition, memorization map, or the home “Your day in Athaar” card; those belong to PR #102 after PR #101 is merged.

## Fixed model

Keep the existing pinned `Abdou/quran-asr-small` Conformer-CTC ONNX Int8 model and Sherpa-ONNX. Do not add or substitute Whisper.

## Runtime design

- Capture mono PCM at 16 kHz from the microphone.
- Keep a bounded 4–6 second rolling window with overlap; apply a local voice-activity/silence gate before scheduling recognition.
- Send immutable PCM windows to a dedicated Dart isolate. Initialize Sherpa bindings and own the OfflineRecognizer entirely inside that isolate; do not share FFI recognizer/stream objects across isolates.
- Serialize recognition requests to prevent unbounded work queues. Drop stale windows when the decoder falls behind.
- Align hypotheses only against the selected ayah passage. Keep the Uthmani source string untouched for rendering; normalize only comparison tokens.
- Require consecutive stable hypotheses before confirming a word. A pause alone is not an omission; finalize discrepancies only after a VAD-confirmed utterance boundary / explicit stop.
- Keep record-then-analyze as a user-selectable fallback mode.
- Do not persist audio by default. Use in-memory PCM buffers and clear them on stop, cancellation, error, and disposal.

## UX states

- Green: confirmed match across consecutive hypotheses.
- Moving cursor: current word being followed.
- Amber: provisional / unstable hypothesis.
- Red: confirmed mismatch only after utterance finalization.

The UI must label recognition as approximate text alignment, not Tajweed, makharij, or religious correctness assessment.

## Required validation

- Unit tests: continuous recitation, long pause, restarting at the beginning of an ayah, repeated similar words, and suppression of unstable hypotheses.
- Widget test: Tasmi screen, mode toggle, and control state.
- Inspect conditional IO/stub exports and imports.
- Run formatter, analyzer with fatal infos, unit tests, widget tests, Android build, and iOS build on the exact PR head before merge.

## Preserved invariants

- Android + iOS.
- Offline-first; no ordinary user accounts.
- FCM and admin notification panel remain unchanged.
