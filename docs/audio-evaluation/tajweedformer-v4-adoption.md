# TajweedFormer V4 adoption decision

**Decision date:** 2026-11-30  
**Status:** APPROVED FOR INTEGRATION; runtime activation remains gated by Quran Lab app-key provisioning and device validation.  
**Scope:** Athaar automatic tasmee and recitation-learning feedback.

## Decision

Adopt Quran Lab's official Flutter SDK, `quranlab_tajweedformer`, as Athaar's **single audio inference engine**. Do not run Sherpa-ONNX alongside it. Remove Sherpa only in the same reviewed change that replaces its inference path and passes CI.

The SDK's model is the one speech/audio model. Quran passage alignment remains deterministic app logic over Athaar's canonical local Hafs text; it is not a second inference engine.

## User experience and architecture

1. The learner explicitly opens tasmee and chooses a surah/ayah range.
2. Athaar checks whether the SDK model is available. If not, explain that the first download needs internet and is approximately 56.5 MB (about 73.8 MB on disk); download only after the learner chooses to prepare the engine.
3. After the verified first download and valid install lease, the model can run offline. The SDK may need to contact Quran Lab again to refresh/validate its lease; do not promise unconditional offline operation forever.
4. Use the SDK microphone session and its streaming decoded output. Keep a Stop action because silence-based auto-stop can be unreliable in noisy environments or with held sounds.
5. Align recognized Arabic units/tokens to the selected canonical local Hafs passage in app code. Surface uncertain recognition as “needs another attempt”; never turn a low-confidence transcript into a definite omission/substitution.
6. Use TajweedFormer's selected heads and calibration metadata for carefully scoped educational observations only after each head's semantics, thresholds and evaluation are reviewed. Do not infer a rule from a raw tensor or invent a scoring formula.
7. Do not report a recitation as religiously correct/incorrect, and do not present automated feedback as a fatwa or substitute for a qualified teacher.

## Important current SDK facts

- Flutter SDK release reviewed: 4.1.0; package: `quranlab_tajweedformer`.
- Flutter 3.41+; Athaar's declared Flutter floor is 3.50.
- Android requires API 26+; add the app's relevant signing-certificate SHA-256 fingerprints in Quran Lab's portal for hardware verification.
- iOS requires iOS 15+, Swift Package Manager integration, and `NSMicrophoneUsageDescription`.
- Model download is encrypted, signed/verified, and remains inside Quran Lab Core; Athaar must not extract, bundle, convert, re-host, or independently cache model weights.
- The current served model build may have `model.reference == null`. Do not assume the SDK provides expected ayah units. A local Hafs-to-token alignment table would need separate design and validation before claiming phoneme-level matching.
- SDK anonymous usage counts/durations and error reports are always sent (no app-side opt-out); documentation says these exclude audio, text, names and device identifiers. Audio is shared only if the learner consents through the SDK's own sharing flow.
- SDK does not score recitation. Athaar owns any downstream interpretation and must keep it confidence-aware.

## Licence and product constraints

The model and SDK use Quran Lab NPL-1.3. Use the SDK only; never extract model weights. Do not charge for the model, access to it, or any feature powered by it. Do not train, fine-tune, or distil another model using the model or its outputs without written permission. Do not present model output as an authoritative religious ruling.

## Integration gates

- Owner creates an app key at https://sdk.quranlab.ai for Android package `com.athaar.athaar` and the actual iOS bundle identifier. Keys stay in local build configuration/approved secret storage and must never be committed or pasted into chat.
- Register debug/upload/Play signing SHA-256 certificates as required by the portal.
- Confirm Android minSdk 26 and iOS deployment target 15+.
- Replace the Sherpa engine and screen capture flow with the SDK microphone/session API.
- Remove `sherpa_onnx` and Sherpa-specific model download/checksum code only after replacement tests are in place.
- Add tests for session lifecycle, uncertain/empty transcript, selected passage alignment, no upload of local recordings, and feature gating when no SDK key exists.
- Run Flutter format, analyze, tests, Android build and exact-head CI. Then complete physical-device checks for first download, airplane-mode operation, permissions, interruptions, memory, battery and thermal behavior.

## Rollback

Keep this work isolated in its own PR. If SDK provisioning, licence review, CI or physical-device validation fails, do not merge a partially working engine. Restore the prior tasmee implementation from the pre-integration commit rather than shipping two engines.

## Sources

- Official SDK README: https://github.com/Quran-Lab/tajweedformer-flutter
- Official API/agent reference: https://github.com/Quran-Lab/tajweedformer-flutter/blob/main/AGENTS.md
- SDK portal and documentation: https://sdk.quranlab.ai/docs/quickstart/flutter
- Licence: https://github.com/Quran-Lab/tajweedformer-flutter/blob/main/LICENSE
