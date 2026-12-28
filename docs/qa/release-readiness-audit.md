# Athaar Release Readiness, Build Artifacts & Signing Audit

**Audit Date:** 2026-12-01  
**Audited Base:** `origin/main` (`ae01a081b2ea65308d19170b885aace6864ee123`)  
**Audited By:** `@release-qa-team`  
**Scope:** Read-only inspection of `.github/workflows/*.yml`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `ios/Runner.xcodeproj/project.pbxproj`, `windows/CMakeLists.txt`, `windows/runner/**`, `tooling/windows/Athaar.iss`, `tooling/bootstrap_mobile_platforms.sh`, `web/**`, `firebase.json`, `vercel.json`, and `pubspec.yaml` (version check only).

> [!IMPORTANT]
> **Production Signing Status:** No production-signed release artifact (Android AAB/APK, iOS IPA/xcarchive, or Windows Authenticode EXE/Setup) is proven to exist or to have been produced from this repository. All automated CI builds on push/PR produce either **debug** builds, **debug-signed** test-release builds, or **unsigned** builds. Production signing workflows exist for Android and Windows only as manual `workflow_dispatch` jobs on `main` gated by external `production` environment secrets.

---

## 1. Executive Summary by Platform

| Platform | Automated CI Build | Build Mode | Signing Status | Checksums (`SHA-256`) | Production Workflow |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Android** (`flutter-ci.yml`) | `app-debug.apk` | Debug | Debug-signed | Not recorded | `android-production-release.yml` (manual `main` only, requires external keystore secrets) |
| **Android** (`flutter-ci.yml`) | `app-release.apk` (arm64) | Release | **Debug-signed** (fallback in `build.gradle.kts`) | Printed to CI log (`sha256sum`) | Same as above |
| **Android** (`publish-public-test-release.yml`) | `Athaar-0.2.1-android-test.apk` (universal) | Release | **Debug-signed** (test prerelease `v0.2.1-test`) | `SHA256SUMS.txt` uploaded to GitHub Release | Same as above |
| **iOS** (`flutter-ci.yml`) | Simulator/Xcode build (`--debug --no-codesign`) | Debug | **Unsigned** (`--no-codesign`) | None; no artifact uploaded | **None** (no release workflow, no `ExportOptions.plist`, no `DEVELOPMENT_TEAM`) |
| **Windows** (`flutter-ci.yml`) | `Athaar-Setup-0.3.0.exe`, `Athaar-Windows-Portable-0.3.0.zip` | Release | **Unsigned** | None | `windows-production-release.yml` (manual `main` only, requires external PFX secrets) |
| **Web** (`flutter-ci.yml`) | `athaar-browser-preview` (`web-preview`), `athaar-web-build` (`web-build`) | Release | N/A (browser bundle) | `web-preview` verifies `sqlite3.wasm` & `drift_worker.js` SHA-256; `web-build` does **not** | `deploy-web` in `flutter-ci.yml` (manual `main` only -> Firebase Hosting `qrcode-4be6b`) |

---

## 2. Platform-by-Platform Audit

### 2.1 Android

- **Identifiers & SDKs (`android/app/build.gradle.kts`, `pubspec.yaml`):**
  - `namespace` and `applicationId`: `com.athaar.athaar` (comment notes: *"Confirm ownership/availability of this application ID before first Play submission."*).
  - `pubspec.yaml` version: `0.3.0+3`.
  - `compileSdk = maxOf(flutter.compileSdkVersion, 37)`, `ndkVersion = "28.2.13676358"`, Java/Kotlin target 17, core library desugaring enabled (`desugar_jdk_libs:2.1.5`).
  - `android/app/google-services.json` is present and conditionally applies `com.google.gms.google-services`.
- **Signing Configuration (`android/app/build.gradle.kts`, `android/.gitignore`):**
  - **No `android/key.properties`, `*.jks`, or `*.keystore` files exist in the repository**, and `android/.gitignore` explicitly ignores `key.properties`, `**/*.keystore`, and `**/*.jks`.
  - `build.gradle.kts` reads `ATHAAR_KEYSTORE_PATH`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, and `ATHAAR_REQUIRE_PRODUCTION_SIGNING` from environment variables.
  - **Critical distinction:** If `ATHAAR_KEYSTORE_PATH` is unset/blank and `ATHAAR_REQUIRE_PRODUCTION_SIGNING != "true"`, `buildTypes.release` silently falls back to `signingConfigs.getByName("debug")`. Therefore, `flutter build apk --release` in `flutter-ci.yml` and `publish-public-test-release.yml` produces **debug-signed release APKs**, not production-signed builds.
- **Permissions (`android/app/src/main/AndroidManifest.xml`):**
  - `INTERNET`, `RECORD_AUDIO`, `POST_NOTIFICATIONS`, `VIBRATE`, `RECEIVE_BOOT_COMPLETED`.
  - `flutter-ci.yml` (`android-build`) and `android-production-release.yml` both verify `android.permission.INTERNET` in the built APK via `aapt dump permissions`.
- **Workflow Findings:**
  - `flutter-ci.yml` (`android-build`): Uploads `athaar-android-debug-apk` (`app-debug.apk`, 14d retention) and `athaar-android-arm64-test-release-apk` (`app-release.apk`, 14d retention). Verifies signature with `apksigner verify --verbose --print-certs` and prints `sha256sum`, but does not upload a checksum file.
  - `publish-public-test-release.yml`: Builds universal release APK, runs `unzip -t`, `zipalign -c -v 4`, `apksigner verify`, `aapt dump badging` (checking `com.athaar.athaar` and `arm64-v8a`), generates `SHA256SUMS.txt`, and publishes GitHub prerelease `v0.2.1-test` with `Athaar-0.2.1-android-test.apk` and `SHA256SUMS.txt`.
    - **Finding (Version Drift):** `publish-public-test-release.yml` hardcodes `0.2.1` / `v0.2.1-test` even though `pubspec.yaml` is `0.3.0+3` and `flutter-ci.yml` uses `ATHAAR_VERSION: "0.3.0"`. Also, `gh release create v0.2.1-test` will fail if tag `v0.2.1-test` already exists on a subsequent push to `main`.
  - `android-production-release.yml`: Manual `workflow_dispatch` on `main` (`environment: production`). Sets `ATHAAR_REQUIRE_PRODUCTION_SIGNING=true`, decodes `ANDROID_KEYSTORE_BASE64` to `$RUNNER_TEMP/athaar-upload.jks`, validates with `keytool -list`, runs `flutter analyze` + selected tests, builds `app-release.aab` and arm64 `app-release.apk`, verifies with `apksigner` and `jarsigner`, prints `sha256sum` to logs, uploads `athaar-android-production-signed` (30d retention), and removes the temporary keystore (`if: always()`).
    - **Gaps:** Does not upload `SHA256SUMS.txt` as part of the artifact; does not stage the Tanzil Quran asset (`assets/content/quran/tanzil-uthmani-v1.1.json`) if it is not already committed on `main`; does not upload to Google Play.

### 2.2 iOS

- **Identifiers & Configuration (`ios/Runner/Info.plist`, `ios/Runner.xcodeproj/project.pbxproj`):**
  - `PRODUCT_BUNDLE_IDENTIFIER`: `com.athaar.athaar` (and `com.athaar.athaar.RunnerTests`).
  - `CODE_SIGN_STYLE = Automatic`, `CODE_SIGN_IDENTITY[sdk=iphoneos*] = "iPhone Developer"`.
  - **No `DEVELOPMENT_TEAM` or `PROVISIONING_PROFILE` is configured.**
  - **No `ios/ExportOptions.plist` (or any `ExportOptions*` file) exists in the repository.**
  - `NSMicrophoneUsageDescription` is present in Arabic in `Info.plist`. `ios/Runner/GoogleService-Info.plist` is present.
- **Workflow Findings:**
  - `flutter-ci.yml` (`ios-build` on `macos-latest`): Runs `flutter build ios --debug --no-codesign`. It does **not** build `Release`, does **not** archive (`.xcarchive`), does **not** export an `.ipa`, and does **not** upload any build artifact.
  - **No iOS production or TestFlight workflow exists** in `.github/workflows/`.
- **Conclusion:** iOS has only an unsigned debug build check in CI. Production/TestFlight distribution is completely unconfigured.

### 2.3 Windows

- **Configuration (`windows/CMakeLists.txt`, `windows/runner/Runner.rc`, `tooling/windows/Athaar.iss`):**
  - Binary name: `athaar.exe`. `Runner.rc` sets `CompanyName` and `LegalCopyright` to `com.athaar`.
  - Inno Setup (`tooling/windows/Athaar.iss`) packages `Athaar-Setup-{AppVersion}.exe` (x64, admin privileges required) and bundles `vc_redist.x64.exe` downloaded at CI runtime from `https://aka.ms/vs/17/release/vc_redist.x64.exe`.
- **Workflow Findings:**
  - `flutter-ci.yml` (`windows-build` on `windows-2022`): Runs `flutter build windows --release`, builds Inno Setup installer (`Athaar-Setup-0.3.0.exe`) and portable zip (`Athaar-Windows-Portable-0.3.0.zip`), and uploads `athaar-windows-installers` (14d retention). **Unsigned**; no SHA-256 checksums recorded or uploaded.
  - `windows-production-release.yml` (`signed-release` on `windows-2022`): Manual `workflow_dispatch` on `main` (`environment: production`). Imports `WINDOWS_SIGNING_PFX_BASE64`, verifies private key and Code Signing EKU (`1.3.6.1.5.5.7.3.3`), builds `flutter build windows --release`, packages `Athaar-Setup-0.3.0.exe` (hardcoded `0.3.0`), signs both `athaar.exe` and `Athaar-Setup-0.3.0.exe` with `signtool.exe` (`SHA256`, DigiCert timestamp `http://timestamp.digicert.com`), verifies with `signtool verify /pa /v`, packages `Athaar-Windows-Portable-0.3.0.zip`, uploads `athaar-windows-production-signed` (30d retention), and deletes the temporary PFX (`if: always()`).
    - **Gaps:** Does not generate/upload `SHA256SUMS.txt`; `vc_redist.x64.exe` is downloaded from `aka.ms` without SHA-256 verification; `0.3.0` is hardcoded instead of read from `pubspec.yaml` or env; does not stage Tanzil asset if missing from `main`.

### 2.4 Web

- **Configuration (`web/index.html`, `web/manifest.json`, `firebase.json`, `vercel.json`):**
  - `vercel.json` explicitly disables Git deployments (`"deploymentEnabled": false`).
  - `firebase.json` configures Firebase Hosting (`"public": "build/web"`) with SPA rewrites and `application/wasm` headers for `**/*.wasm`.
- **Workflow Findings (`flutter-ci.yml`):**
  - `web-preview` (runs on `main` and two `design/*` branches): Downloads `drift-2.35.4` `sqlite3.wasm` and `drift_worker.js` **with `sha256sum --check` verification**, builds `flutter build web --release --base-href "/"`, verifies non-empty files, and uploads `athaar-browser-preview` (14d retention).
  - `web-build` (runs on all CI triggers): Downloads `sqlite3.wasm` and `drift_worker.js` **without `sha256sum --check`**, builds `flutter build web --release` injecting 7 `ATHAAR_FIREBASE_*` variables (`vars.*`), and uploads `athaar-web-build` (14d retention).
  - `deploy-web`: Manual `workflow_dispatch` on `main` (`environment: production`). Validates 5 of the 7 `ATHAAR_FIREBASE_*` variables, authenticates via GCP Workload Identity Federation (`GCP_WIF_PROVIDER`, `GCP_SERVICE_ACCOUNT`), and runs `firebase deploy --only hosting --project qrcode-4be6b --non-interactive`.
    - **Gap:** `web-build` lacks SHA-256 verification on downloaded `sqlite3.wasm` and `drift_worker.js` (unlike `web-preview`).

### 2.5 Notification Dispatcher (`notification-dispatcher.yml`)

- Runs every 5 minutes (`*/5 * * * *`) or via `workflow_dispatch` in `environment: production`.
- Authenticates via GCP Workload Identity Federation (`GCP_WIF_PROVIDER`, `GCP_SERVICE_ACCOUNT`) and runs `npm run dispatch` in `worker/notifications` against `FIREBASE_PROJECT_ID: qrcode-4be6b`.

---

## 3. Required GitHub Secrets & Variables Inventory

No secret values exist in the repository. The workflows require the following external GitHub configuration (all production deployment/signing jobs target the `production` GitHub Environment):

| Workflow / Job | Type | Name | Purpose |
| :--- | :--- | :--- | :--- |
| `android-production-release.yml` | Secret | `ANDROID_KEYSTORE_BASE64` | Base64-encoded upload/release `.jks` keystore |
| `android-production-release.yml` | Secret | `ANDROID_KEY_ALIAS` | Key alias inside the keystore |
| `android-production-release.yml` | Secret | `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `android-production-release.yml` | Secret | `ANDROID_KEY_PASSWORD` | Key alias password |
| `windows-production-release.yml` | Secret | `WINDOWS_SIGNING_PFX_BASE64` | Base64-encoded Authenticode `.pfx` (must include private key + Code Signing EKU `1.3.6.1.5.5.7.3.3`) |
| `windows-production-release.yml` | Secret | `WINDOWS_SIGNING_PFX_PASSWORD` | Password for `.pfx` |
| `flutter-ci.yml` (`deploy-web`) & `notification-dispatcher.yml` | Secret | `GCP_WIF_PROVIDER` | Google Cloud Workload Identity Federation provider |
| `flutter-ci.yml` (`deploy-web`) & `notification-dispatcher.yml` | Secret | `GCP_SERVICE_ACCOUNT` | GCP service account for Firebase Hosting & FCM dispatch |
| `flutter-ci.yml` (`web-build` / `deploy-web`) | Variable (`vars`) | `ATHAAR_FIREBASE_API_KEY`, `ATHAAR_FIREBASE_APP_ID`, `ATHAAR_FIREBASE_MESSAGING_SENDER_ID`, `ATHAAR_FIREBASE_PROJECT_ID`, `ATHAAR_FIREBASE_AUTH_DOMAIN`, `ATHAAR_FIREBASE_STORAGE_BUCKET`, `ATHAAR_FIREBASE_MEASUREMENT_ID` | Firebase Web SDK `--dart-define` configuration |
| `flutter-ci.yml` (`finalize-generated-sources`) & `publish-public-test-release.yml` | Built-in Token | `GITHUB_TOKEN` (`contents: write`) | Committing formatted/generated CI artifacts and creating GitHub prereleases |

---

## 4. External Accounts, Approvals & Prerequisites Outside GitHub

1. **Google Play Console:**
   - Verified Google Play Developer account.
   - Confirmation that package ID `com.athaar.athaar` is registered/owned by the project.
   - Upload key / Play App Signing setup (corresponding to `ANDROID_KEYSTORE_BASE64`).
   - Store listing, privacy policy public HTTPS URL, Data Safety declarations (accounting for `INTERNET`, `RECORD_AUDIO`, `POST_NOTIFICATIONS`, Firebase/AlQuran Cloud network calls), and internal/closed testing track release (manual upload or future Play Publisher integration, as none exists in CI).
2. **Apple Developer Program & App Store Connect / TestFlight (or Codemagic):**
   - Paid Apple Developer Program membership.
   - Registered App ID `com.athaar.athaar`, Apple Distribution certificate, and App Store / Ad-Hoc provisioning profiles.
   - `ios/ExportOptions.plist` and `DEVELOPMENT_TEAM` configuration.
   - Either GitHub Actions macOS signing secrets (`.p12` + provisioning profile or App Store Connect API key) or an external macOS CI/CD service such as **Codemagic** (no `codemagic.yaml` or Fastlane setup exists in the repo).
3. **Windows Authenticode / Microsoft Store:**
   - Code-signing certificate (`.pfx` with Code Signing EKU) from a publicly trusted CA for `signtool.exe` (and SmartScreen reputation building).
   - If targeting Microsoft Store: Microsoft Partner Center account, MSIX packaging, and store certification (not currently configured; only Inno Setup `.exe` + `.zip` exist).
4. **Firebase & Google Cloud Platform (`qrcode-4be6b`):**
   - GCP Workload Identity Federation configured to trust this GitHub repository's `production` environment.
   - IAM roles on `GCP_SERVICE_ACCOUNT` for Firebase Hosting deploy and FCM messaging.
   - GitHub `production` environment protection rules (required reviewers) configured in repository settings.

---

## 5. Summary of Actionable Gaps

1. **iOS release pipeline is missing:** No production signing, no `ExportOptions.plist`, no `DEVELOPMENT_TEAM`, and no IPA/TestFlight build job.
2. **Release artifact checksums are inconsistent:** `publish-public-test-release.yml` uploads `SHA256SUMS.txt`, but `android-production-release.yml` only logs `sha256sum` to stdout and `windows-production-release.yml` / `windows-build` do not generate checksums at all.
3. **Unverified binary downloads in CI:** `web-build` downloads `sqlite3.wasm` and `drift_worker.js` without SHA-256 verification (unlike `web-preview`), and `windows-build` / `windows-production-release.yml` download `vc_redist.x64.exe` from `aka.ms` without hash verification.
4. **Version & tag drift:** `publish-public-test-release.yml` hardcodes `0.2.1` / `v0.2.1-test` (and `gh release create` fails if the tag exists), while `pubspec.yaml` is `0.3.0+3` and `flutter-ci.yml` / `windows-production-release.yml` hardcode `0.3.0`.
5. **Production workflows assume pre-staged Quran assets:** `android-production-release.yml` and `windows-production-release.yml` do not run `acquire-quran-source` or copy `tanzil-uthmani-v1.1.json` if it is not already committed on `main`.

---

## Release scope update — 2026-12-04

D-019 supersedes earlier Firebase Auth/Firestore/FCM first-release assumptions. The target is simultaneous Android/iOS distribution with local-only user data. A successful CI build does not certify offline behavior or production readiness. Verify the exact-head dependency lock, generated native plugin registrants, offline first launch, local database persistence, local reminders, and explicit user-initiated content downloads before release. Physical-device tests and production signing remain separate mandatory gates.


## Feature-branch update — 2026-12-06

The audit above is a historical read-only audit of `origin/main` at `ae01a081`. It is not a description of the current feature branch. The current dual-platform launch branch now includes:

- `.github/workflows/ios-production-release.yml`: protected manual App Store IPA workflow, restricted to `main` and the `production` environment.
- `docs/ios-production-signing.md`: exact required environment secrets and setup steps.
- The workflow validates the Apple Team ID, bundle identifier, profile expiry, App Store distribution flag, and production APNs entitlement before signing; it verifies the IPA signature and signed APNs entitlement afterward.
- This workflow is new on the feature branch and has **not** been executed with real Apple signing credentials. No signed IPA or TestFlight upload is proven.
- The branch still requires latest exact-head CI, Apple signing secrets, physical-device QA, and App Store metadata/review. The workflow is not present on `main` until the pull request is reviewed and merged.

The release signing inventory for this feature branch uses these iOS GitHub Environment secrets: `APPLE_TEAM_ID`, `IOS_DISTRIBUTION_CERTIFICATE_BASE64`, `IOS_DISTRIBUTION_CERTIFICATE_PASSWORD`, `IOS_PROVISIONING_PROFILE_BASE64`, and `IOS_KEYCHAIN_PASSWORD`. This supersedes the older unimplemented iOS secret list in the historical audit above.


---

# Revalidation — 2026-12-28

**Current main inspected:** `1d09f4e79853844aff5d1a9c4becbe34ee9eb71d` (2026-12-15).  
**Purpose:** Refresh the 2026-12-01 audit against the current integration line. The original platform workflow/signing findings remain useful, but the old audited base and pre-#99 QCF assumptions are not current.

## Executive decision

**Not ready for public/store release.** The app now has substantially more functionality merged, but current-head CI, content/source reconciliation, physical-device QA, backup/restore acceptance, and production signing remain open.

## Current repository state

- No open pull requests were returned by the GitHub repository query.
- Latest feature PR #105 was merged on 2026-12-15.
- GitHub Actions Flutter CI run #2224 for the audited main SHA was queued at 2026-12-28 19:22 UTC. Recheck the run before claiming CI is green.
- GitHub reports `main` as not protected. Required review/status checks are not enforced by branch protection at this time.
- This refresh did not execute Flutter commands or physical-device tests.

## Merged implementation since the original audit

Verified merged PRs include:
- #93 offline-first Android/iOS with admin push broadcasts;
- #96 reciter catalogue cache;
- #98 explicit tafsir/translation downloads;
- #99 licensed Amiri Quran + Tanzil reflowable renderer;
- #100 simplified navigation/download hub;
- #101 live word-by-word Tasmi;
- #102 memorization, confirmed mistakes and spaced review;
- #103 separate basmala rendering;
- #104 standalone offline downloaded-text reader;
- #105 premium connected Mushaf and offline Tasmi quiz/report.

Earlier merged foundations include #77 sharing/points, #80 background audio, #81 backup/reminders/content-manifest/admin-notification lifecycle, #82 adhkar catalogue, #83 offline tafsir pack store, #84 Android icon, #85 word-meaning rights review and #89 page-group integrity tests.

## Current blockers

### Quran renderer and page integrity
PR #99 removed the `qcf_quran_plus` dependency and replaced its renderer with an Athaar-owned reflowable Tanzil text renderer using Amiri Quran Regular 1.003 under SIL OFL 1.1. The implementation intentionally does **not** claim to reproduce printed Madinah Mushaf line layout. The old QCF-specific blocker in `docs/CONTENT_SOURCES.md` and this audit's earlier sections must be reconciled against the current packaged dependency/assets. Do not claim the rights register is updated until that comparison is completed.

The 604 logical page groups still need current-head automated revalidation plus human and physical-device checks for RTL, shaping, page boundaries, markers, selection, text scaling, themes, scrolling and performance.

### Offline first launch and adhkar
OpenDua v0.0.4 is integrated as a 267-entry / 132-chapter catalogue, but entries remain unreviewed pending qualified scholarly review. The content register describes an initial successful online import followed by offline reuse; that is not proof that a fresh install in airplane mode has the full catalogue. Test this exact acceptance path.

### Backup and restore
PR #81 provides backup/restore navigation and lifecycle integration. Issue #67 remains open for complete local user-data export, restore, reset and acceptance. The former `feat/backup/local-user-data-backup` branch is 3 commits ahead and 115 behind main; do not merge it wholesale. Implement/rebase only on a fresh main-based branch after checking ownership and current Drift contracts.

### Tafsir, translation and lexicon
Al-Jami' Al-Wajiz is the currently rights-cleared tafsir edition for verbatim redistribution under its recorded CC BY-ND 4.0 terms. Other editions remain individually gated. Arabic word meanings must not be invented or represented as authoritative from generated text.

### Audio and Tasmi
PRs #80/#96 provide playback/download foundations; physical-device checks remain necessary for background lifecycle, interruptions, Bluetooth/headset behavior, resume, offline playback and deletion. PRs #101/#105 provide text matching and study UX, not Tajweed/makharij/harakah grading. Keep uncertainty visible and do not upload recordings or rehost provider audio.

### Privacy, accessibility and production release
Verify public privacy disclosures, actual permissions/data flows, source/licence screen, support/reporting path, backup/deletion behavior and accessibility on devices. Android production AAB, iOS signed Archive/TestFlight and Windows signed installer are not evidenced as completed. Owner-managed signing credentials and store setup remain required.

## Stale branch triage

| Branch | Ahead | Behind | Paths / risk | Decision |
|---|---:|---:|---|---|
| `agent/qa/offline-first-audit` | 5 | 136 | Drift database root, app bootstrap, migration tests | Do not merge; coordinate database/integration owners and re-author current-main tests |
| `feat/backup/local-user-data-backup` | 3 | 115 | Backup service/screen/tests | Reference only for open issue #67; rebuild on current main |
| `agent/accessibility/reading-a11y-audit` | 3 | 136 | Design system, home, settings | Port only individually verified changes after a current audit |
| `agent/tafsir/63-offline-pack-store-main-rebased` | 6 | 114 | Tafsir store/tests | Superseded by merged #83; do not reintroduce |
| `agent/ux/persistent-accessible-text-scaling` | 6 | 136 | App shell/settings | Review current behavior before any selective port |

These comparisons are branch ancestry and changed-path evidence, not test evidence.

## Execution order

1. Recheck exact-head CI for `1d09f4e` and enable branch protection.
2. Revalidate Quran/page integrity and finish physical-device Mushaf QA.
3. Implement issue #67 on a fresh main-based branch with complete round-trip/corruption/rollback tests.
4. Verify first-launch airplane-mode behavior and scholarly review state for adhkar.
5. Complete physical-device audio/Tasmi, notifications, accessibility and install/upgrade QA.
6. Reconcile `docs/CONTENT_SOURCES.md` with the current Amiri renderer and packaged assets.
7. Finish signing, privacy/store disclosures and owner release approval.

## Evidence boundary

This is a GitHub metadata/document review. It does not prove successful Flutter execution, legal advice, real-device correctness, or availability of owner-held signing credentials. Keep those gates open until evidence is attached.


### Backup implementation — code inspection clarification

A focused read of current-main `lib/features/backup/data/local_backup_service.dart`, `backup_restore_screen.dart` and the backup tests shows that the core implementation is already present:
- schema-versioned JSON envelope with SHA-256 payload checksum;
- export of user-owned settings, reading position, bookmarks, notes, memorization, custom adhkar, reminders, activity points, recitation sessions/mistakes and review schedule;
- exclusion of canonical Quran/OpenDua reference content;
- schema-v1 compatibility, transactional restore/upsert, and user-data wipe that preserves reference data;
- tests for round-trip, legacy-v1, tamper/checksum rejection, idempotency and wipe preservation.

The remaining visible product gaps are narrower than the old branch suggests:
- export currently generates JSON for copy/share as text; it does not provide a dedicated file-save action;
- restore currently accepts pasted JSON/clipboard text; a file-picker import path is not evidenced;
- the screen does not show a parsed backup preview and explicit replace/merge confirmation before restore;
- tests do not establish real file I/O, interrupted file operations, physical-device storage behavior, or every failure/rollback case.

Therefore, issue #67 should **extend the existing current-main implementation**, not reintroduce the old branch wholesale or rewrite the already-integrated service.


### Admin notification dispatcher — live deployment blocker

The latest scheduled dispatcher run inspected (#89, 2026-12-28 08:46 UTC) failed in the `Dispatch queued FCM campaigns` step. The Firestore error is `FAILED_PRECONDITION: The query requires an index` for collection group `notificationCampaigns` with `status ASCENDING`, `scheduledFor ASCENDING` (Firestore also appends `__name__ ASCENDING`). The same failure appears in several recent scheduled runs.

The repository already declares this composite index in `firestore.indexes.json`, and `firebase.json` points to that file. The evidence therefore points to the index not being deployed/ready in the configured Firebase project `qrcode-4be6b`, rather than the index definition being absent from Git. Required operational action: deploy the declared Firestore indexes to that project (for example, `firebase deploy --only firestore:indexes --project qrcode-4be6b`), wait for index readiness, then rerun the dispatcher and verify a scheduled campaign. This changes live Firebase infrastructure and was **not** performed as part of this documentation PR.
