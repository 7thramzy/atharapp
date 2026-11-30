# Issue #42 handoff — TajweedFormer V4 single-engine adoption

- Date: 2026-11-30
- Agent role: Integration lead
- Issue: https://github.com/7thramzy/atharapp/issues/42
- Branch: agent/audio/42-tajweedformer-single-engine
- Base commit: 55160336095ec9848bc6ca86488442dee354ea29
- SDK source: Quran-Lab/tajweedformer-flutter at 91b9ff51fc4c76ba57edbb20aa40fd5b4cf7a9e7 (4.1.0)

## Files changed

- pubspec.yaml — pinned official SDK source; removed sherpa_onnx and the app-managed record package.
- pubspec.lock — records the pinned SDK git dependency.
- lib/features/quran_study/data/tasmi_engine_io.dart — SDK client/model/session adapter.
- lib/features/quran_study/data/tasmi_engine_stub.dart — unsupported-platform implementation.
- lib/features/quran_study/presentation/tasmi_screen.dart — SDK-managed microphone, model download, streaming output, stop/cancel and privacy/limitations disclosure.
- Removed the Sherpa matcher, app-managed WAV recording helpers/tests, and the retired candidate-specific ASR inference runner/dependencies. The remaining transcript-metrics script is text-only.
- android/app/build.gradle.kts — Android minSdk 26.
- docs/audio-evaluation/tajweedformer-v4-adoption.md — current SDK and safety constraints.
- docs/qa/audio-device-test-plan.md — SDK integration QA matrix.
- This handoff.

## Implementation status

- Implemented: TajweedFormer-only inference adapter and UI session lifecycle.
- Implemented: on-demand SDK model download with progress; no model weights or setup keys are stored in the repository.
- Implemented: display of model-decoded output only. No transcript-vs-ayah diff, Tajweed score, or unvalidated rule feedback.
- Implemented: removal of Sherpa and the old local WAV recording/matcher path.
- Pending: dependency resolution/lockfile verification, Flutter format/analyze/tests, Android build and exact-head CI.
- Pending: Quran Lab app key, Android signing certificate registration and live model download test.
- Pending: iOS App Attest/provisioning validation and physical-device QA.
- Pending release gate: update the privacy policy and store data declarations for always-on anonymous SDK telemetry and optional learner-consented audio sharing.
- The shared docs/ROADMAP.md still contains the pre-migration Sherpa status and should be refreshed by the project coordinator after review.

## Validation

- Reviewed official Flutter SDK source at commit 91b9ff51fc4c76ba57edbb20aa40fd5b4cf7a9e7.
- Confirmed the SDK uses its own microphone session and returns decoded chunks/final heads.
- Confirmed the current model build may not provide ayah reference data; no app-side alignment/scoring is enabled.
- Flutter format/analyze/tests/build have not yet been run in this environment.
- No physical Android or iOS device testing has been performed.

## Blockers / owner setup

1. Provision a Quran Lab apps key for Android package com.athaar.athaar and iOS bundle identifier com.athaar.athaar; store it only in private build configuration and pass it as --dart-define=QURANLAB_KEY=....
2. Register Android debug/upload/Play signing SHA-256 certificates in the portal.
3. Configure iOS App Attest capability and matching provisioning profile before production validation.
4. Use a development key on Android emulator and iOS Simulator.

## Known limitations

- SDK anonymous usage/error telemetry is always enabled; audio sharing requires learner consent in the SDK sheet.
- First model download requires internet; the SDK may need connectivity to refresh its install lease.
- TajweedFormer output is recognition data, not a Tajweed or religious verdict.
- No ayah alignment or Tajweed hints are enabled until official reference/calibration semantics and test vectors are available.

## Next action

Run CI on this branch, resolve any API/lockfile issues, then validate with an owner-provisioned development key on Android hardware.
