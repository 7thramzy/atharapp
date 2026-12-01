# Release QA Team — Workflows, Artifacts & Signing Audit Handoff

**Date:** 2026-12-01  
**Agent:** `@release-qa-team`  
**Branch:** `agent/release/workflows-signing-audit`  
**Base Commit:** `ae01a081b2ea65308d19170b885aace6864ee123` (`origin/main`)

## Changed Paths

- `docs/qa/release-readiness-audit.md` — comprehensive, evidence-based audit of CI/release workflows, debug vs. release vs. signed artifacts across Android/iOS/Windows/Web, SHA-256 checksum coverage, GitHub Secrets/Variables inventory, and external account/approval prerequisites.
- `docs/agents/handoffs/release-qa.md` — this handoff file.

*(No workflow, Gradle, Xcode, CMake, Web, `pubspec.yaml`, `STATUS.md`, `WORK_BOARD.md`, or PR #43/#45/#46/#47 files were modified.)*

## Key Audit Findings

1. **No production-signed release is proven:** Automated CI builds produce debug (`app-debug.apk`, iOS `--debug --no-codesign`), debug-signed release (`app-release.apk` in `flutter-ci.yml` and `publish-public-test-release.yml`), or unsigned (`windows-build` installer/portable zip) artifacts.
2. **Production workflows are manual and secret-gated:** `android-production-release.yml` and `windows-production-release.yml` require manual `workflow_dispatch` on `main` in the `production` GitHub environment with external keystore/PFX secrets.
3. **iOS release is unconfigured:** No `ExportOptions.plist`, no `DEVELOPMENT_TEAM`, and no iOS release/TestFlight workflow exist.
4. **Checksum & download verification gaps:** `web-build` downloads `sqlite3.wasm` / `drift_worker.js` without SHA-256 checks (unlike `web-preview`); `windows-build` and `windows-production-release.yml` download `vc_redist.x64.exe` without hash verification and do not upload `SHA256SUMS.txt`; `android-production-release.yml` logs `sha256sum` to stdout without uploading `SHA256SUMS.txt`.
5. **Version drift:** `publish-public-test-release.yml` hardcodes `0.2.1` / `v0.2.1-test`, whereas `pubspec.yaml` is `0.3.0+3` and `flutter-ci.yml` / `windows-production-release.yml` use `0.3.0`.

## Validation

- Read-only inspection of all 5 workflows in `.github/workflows/`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `ios/Runner.xcodeproj/project.pbxproj`, `windows/CMakeLists.txt`, `windows/runner/Runner.rc`, `tooling/windows/Athaar.iss`, `tooling/bootstrap_mobile_platforms.sh`, `web/**`, `firebase.json`, `vercel.json`, and `pubspec.yaml` (version header).
- Verified absence of `android/key.properties*`, `ios/ExportOptions*`, `.jks`, `.keystore`, `.p12`, `.pfx`, and `.mobileprovision` in the repository.
- No code or tests were modified; no test suite run was required for this documentation/audit branch.

## Known Gaps & Next Action

- External accounts and secrets (Google Play, Apple Developer/TestFlight or Codemagic, Windows Authenticode PFX, GCP WIF / Firebase `qrcode-4be6b`) must be provisioned outside GitHub before any production-signed build can be generated.
- **Next action:** Integration lead (`@coordinator`) to review `docs/qa/release-readiness-audit.md` and `docs/agents/handoffs/release-qa.md` on branch `agent/release/workflows-signing-audit`.
