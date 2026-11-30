# TajweedFormer V4 adoption decision

**Decision date:** 2026-11-30  
**Status:** APPROVED; SDK adapter implemented on the issue branch. Runtime activation remains gated by an owner-provisioned Quran Lab app key and device validation.  
**Scope:** Athaar automatic tasmee and recitation-learning feedback.

## Decision

Adopt Quran Lab's official Flutter SDK, quranlab_tajweedformer, as Athaar's **single audio inference engine**. The integration pins the official Flutter plugin repository at commit 91b9ff51fc4c76ba57edbb20aa40fd5b4cf7a9e7 (SDK 4.1.0). Sherpa-ONNX, its candidate inference harness, and the app-managed WAV capture path are removed from the active project implementation. The remaining transcript-metrics helper is text-only and does not perform inference.

The SDK owns microphone capture, model download/verification, protected storage, lease handling and its learner-controlled recording-sharing flow. Athaar must not extract, bundle, convert, re-host or independently cache model files.

## Current implementation behavior

1. The learner chooses a surah and ayah range locally.
2. The first model download is initiated only after the learner taps the prepare button. It requires internet and is about 56.5 MB (about 73.8 MB on disk).
3. After the first verified download and a valid lease, inference runs on-device without a continuous connection. The SDK may need to contact Quran Lab to refresh/validate the lease; Athaar must not promise permanent offline availability.
4. The SDK microphone session handles permission and capture. The screen supports manual stop and SDK silence completion; a take ends when the app leaves the foreground.
5. The app displays the model's decoded output as **what the model heard**. It does not compare decoded tokens/text with the selected Quran passage and does not label omissions, substitutions, or Tajweed errors.
6. The current served model build may have no ayah reference data. Until Quran Lab supplies a supported reference and the relevant engine guide/test vectors define validated semantics, Athaar must not implement phoneme/ayah alignment, Tajweed scoring, thresholds, or guessed rules.
7. The app does not present output as a religious ruling or a substitute for a qualified teacher.

## SDK and platform facts

- Official Flutter plugin source: Quran-Lab/tajweedformer-flutter, pinned to commit 91b9ff51fc4c76ba57edbb20aa40fd5b4cf7a9e7 (4.1.0).
- Flutter 3.41+; Athaar's declared Flutter floor is 3.50.
- Android requires API 26+ and supported ARM device ABIs. The plugin manifest supplies microphone/network permissions. Add the relevant app-signing SHA-256 certificates to the app key in Quran Lab's portal.
- iOS requires iOS 15+, Swift Package Manager integration, NSMicrophoneUsageDescription, and App Attest for hardware attestation on newly registered apps. Athaar already declares the microphone usage description and iOS deployment target; the App Attest capability and provisioning must be configured in the Apple developer account before production validation.
- The SDK's first model() call downloads and verifies the model. It remains encrypted and runs inside Quran Lab Core.
- Anonymous usage counts/durations and error reports are always sent by the SDK. The SDK documentation says these do not contain audio, recognized text, names or device identifiers. Audio is shared only after the learner explicitly agrees in the SDK's own consent sheet.
- The SDK microphone session ends when the app leaves the foreground. Keep manual Stop and explain interrupted/background sessions.

## Licence and product constraints

The SDK and model use Quran Lab NPL-1.3. Never charge for the model, access to it, or any feature it powers. Never train, fine-tune or distil another model using the model or its outputs. Use the model only through the official SDK. Do not present model output as an authoritative religious ruling.

## Owner provisioning

- Create one app key in the Quran Lab portal for Android package com.athaar.athaar and iOS bundle identifier com.athaar.athaar.
- Keep the app key in local build configuration or approved private CI secret storage; never commit it or paste it into chat.
- Supply it at build time with --dart-define=QURANLAB_KEY=...
- Register the appropriate Android SHA-256 signing certificates.
- Configure App Attest for iOS and ensure the provisioning profile includes the capability.
- Emulator and iOS Simulator builds need a development key; a production key is not a substitute.

## Validation gates

- Resolve and commit the dependency lockfile from the pinned SDK source.
- Run Flutter format, analyze, all tests and Android debug build on the exact PR head.
- Verify the SDK key is accepted and the model's first download completes.
- Test offline operation after first download and the needs_connection lease-refresh case.
- Test microphone denial/grant, manual stop, silence completion, backgrounding, audio interruption and route changes.
- Verify the Quran Lab consent sheet and learner choice; confirm no audio is shared before consent.
- Complete Android physical-device QA. iOS remains gated on an Apple device/build, App Attest and signing.
- Update the privacy policy and store data declarations to disclose always-on anonymous SDK telemetry and the learner-controlled optional audio-sharing flow before release.
- Never mark device validation complete based on mocks, CI or an emulator alone.

## Rollback

Keep the integration isolated in its own PR. If dependency resolution, SDK provisioning, CI or physical-device validation fails, do not merge a partially working engine. Restore the pre-integration tasmee implementation from the issue's base commit rather than shipping two inference engines.

## Sources

- Official Flutter SDK source: https://github.com/Quran-Lab/tajweedformer-flutter
- Official Flutter quick start: https://sdk.quranlab.ai/docs/quickstart/flutter
- Official SDK guide and licence: https://github.com/Quran-Lab/tajweedformer-flutter/blob/main/AGENTS.md
