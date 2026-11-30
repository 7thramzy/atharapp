# Issue #42 handoff — TajweedFormer V4 single-engine adoption

- Date: 2026-11-30
- Agent role: Integration lead
- Issue: https://github.com/7thramzy/atharapp/issues/42
- Branch: `agent/audio/42-tajweedformer-single-engine`
- Base commit: `55160336095ec9848bc6ca86488442dee354ea29`
- Current head: `9e4495920db2767d371f616a2a85bdcd9788be98`

## Files changed
- `docs/audio-evaluation/tajweedformer-v4-adoption.md` — records the approved single-engine architecture, SDK facts, privacy/licence constraints, integration gates and rollback.

## Implementation status
- Architecture decision documented.
- GitHub issue and isolated branch created.
- No production code/dependencies changed yet.
- Sherpa remains in the current app until the TajweedFormer adapter and UI replacement are implemented and validated. This is intentional; removing it before replacement would break the existing tasmee flow.

## Validation
- Reviewed official Quran Lab Flutter SDK README and AGENTS.md, including the current package version, documented Dart API, platform requirements, model size, offline/lease behavior, telemetry and NPL-1.3 constraints.
- Reviewed Athaar's current pubspec, tasmee UI/engine, Android Gradle config, iOS Info.plist, roadmap, security notes and audio QA plan.
- Flutter format/analyze/tests/build not run in this session; no local Flutter runtime was used.
- No physical-device testing performed.

## Blockers / required owner action
1. Create an Athaar app key in https://sdk.quranlab.ai for Android package `com.athaar.athaar` and the actual iOS bundle ID. Do not paste the key into chat or commit it. Provide it only through local `--dart-define=QURANLAB_KEY=...` or approved private CI secret storage.
2. Add the relevant debug/upload/Play signing SHA-256 certificates in the portal. Do not share private signing material.
3. Confirm the iOS bundle identifier and minimum deployment target before enabling iOS builds.

## Known limitations
- Current SDK build can report `model.reference == null`; app-side expected ayah unit alignment is not supplied by the SDK. A safe text-level alignment path must be implemented separately.
- The SDK returns inference outputs, not a Tajweed verdict. Any educational feedback requires reviewed per-head semantics and calibration; no scoring should be invented.
- Anonymous SDK usage/error telemetry is always enabled; the learner's audio is shared only after consent.

## Next action
Implement the SDK-backed engine and TasmiScreen microphone/session lifecycle, add tests, remove Sherpa only after the replacement passes CI, and update the audio device QA plan.