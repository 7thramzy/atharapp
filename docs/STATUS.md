# Athaar project status

## Latest verified snapshot — 2026-12-02

- **Current main:** `ae01a081b2ea65308d19170b885aace6864ee123`.
- **PR #44:** merged into `main` on 2026-12-01 as `ae01a081`. It adds first-launch notification permission handling, silent opted-in FCM restoration, and admin-only notification UI visibility backed by custom-claim authorization and Firestore rules.
- **Open implementation/review PRs at this snapshot:** PR #43 (TajweedFormer integration), PR #45 (Arabic word-by-word source-rights review), and PR #46 (tafsir/translation rights review). Do not treat any of these as merged or shipped.
- **PR #37:** closed without merge on 2026-11-28. Its earlier implementation notes below are historical and are not evidence of current `main`.
- **Flutter CI on main:** run [46744638380](https://github.com/7thramzy/atharapp/actions/runs/46744638380). The notification authorization tests, widget tests, QCF tests, audio metric tests, offline recitation tests, static analysis and Drift tests passed. FCM worker validation and Tanzil source acquisition passed. Windows and Web builds passed. At the last inspection, the Android job had completed its build/signature/merged-manifest steps but was still running post-job cleanup, and the iOS simulator job was queued. Check the exact run before describing all platform builds as complete.
- **Android test-release publishing:** run [46744638269](https://github.com/7thramzy/atharapp/actions/runs/46744638269) built and verified the APK, including its merged `INTERNET` permission, but release publication failed because the fixed tag `v0.2.1-test` already existed. The workflow is being changed to publish a unique immutable prerelease tag per workflow run. This artifact is test/debug-signed, not a production Play Store build.
- **Release blockers remain:** QCF asset redistribution rights, physical-device Mushaf/audio QA, full 604-page verification, production signing, public privacy-policy/legal review, and store/device acceptance. Successful CI is not equivalent to release readiness.

The remainder of this document records a 2026-11-28 historical snapshot and should be read as historical evidence, not as a live status report.

**Last verified:** 2026-12-02  
**Default branch:** `main`  
**Current phase:** Integration and release-gate closure. Core local-first Flutter workflows are on `main`; the latest Quran/audio/memorization integration is under review in PR #37 and is not yet merged.

## Completed on main

- Flutter foundation, Arabic-first UI, Riverpod, GoRouter, Drift/SQLite and local-first workflows.
- Reader/search/bookmark/note/import foundation and local adhkar/memorization/personal-impact workflows.
- Drift schema v2 and migration coverage.
- PR #36 merged: privacy-policy draft and release acceptance checklist. The privacy policy is an internal draft only; it is not published or legally approved.
- Official Tanzil Uthmani v1.1 source acquisition/provenance work is maintained with a source manifest. Canonical Quran payload must remain verbatim.

## Historical integration candidate — PR #37 (closed without merge on 2026-11-28)

PR: https://github.com/7thramzy/atharapp/pull/37  
Branch: `agent/release/integrated-quran-audio-candidate`  
Current head: `b45b6d08c172b472b2d2eb11a1965cbc8bda255b`

The integration candidate consolidates:
- QCF Hafs renderer ayah-order correction and regression coverage across cached parsed lines.
- Standalone basmala in the local text reader, preserving Al-Fatihah and At-Tawbah exceptions and canonical source text.
- Audio playback controls, reciter identifier validation, trusted HTTPS audio-host validation, and Quran reference bounds.
- Memorization range validation and local-store safeguards.
- Structural Hafs Mushaf and boundary regression tests.

### Exact-head CI status

- CI run `46154459793` passed on parent commit `fac079d07d21c467f54d7e21b7499f687671ecf8`: Tanzil acquisition, format/analyze/tests, Android debug and ARM64 test-release builds, Windows release/installer, and unsigned iOS simulator build.
- The Android ARM64 test APK was signed with a CI Debug certificate, not a production key. It is not a public release.
- The synchronized commit `d4b7d9030c6abd66e2c6730073b227d54d218da9` includes current `main` and the prior integration candidate. The canonical Quran payload was parsed and compared; only `manifest.retrievedAtUtc` differs.
- Subsequent documentation and privacy-disclosure commits are on the current PR head `b45b6d08c172b472b2d2eb11a1965cbc8bda255b`.
- Exact-head workflow run `46158200030` is running for the current PR head. Do not merge until every required job succeeds.
- PR #37 remains Draft and unmerged. Do not distribute CI artifacts as a finished release.

## Release blockers — do not mark complete without evidence

1. **QCF assets:** the package's MIT code licence does not establish redistribution rights for its bundled font/page-data assets. Exact provenance and applicable official permissions must be demonstrated, or the assets replaced with a rights-cleared alternative.
2. **Physical Mushaf QA:** compare representative pages, RTL ordering, glyph shaping, basmala and navigation on real Android hardware against an approved reference. CI structural tests are not visual QA.
3. **Full page verification:** complete independent 604-page boundary/content mapping checks and a documented human review sample.
4. **Audio rights and offline behavior:** verify the exact reciter/recording permissions for streaming, caching and offline downloads. Exercise background playback, lock screen, Bluetooth, audio focus, interruptions and offline transitions on physical devices.
5. **Automated tasmee / ASR:** no production ASR-based verse recognition, omission/repetition detection, or Tajweed assessment is approved. The current candidate is research-only; local recording/playback is not automated tasmee.
6. **Word-by-word Arabic meanings:** no Arabic lexical edition is approved for bundling. Do not invent meanings or treat an English morphology/gloss resource as an Arabic dictionary.
7. **Privacy:** complete owner/legal identity, jurisdiction, support contact, public HTTPS policy, actual data flows, retention/deletion behavior and legal review. PR #36 only added a draft and checklist.
8. **Production signing:** configure Android production signing and produce a signed AAB; configure Apple signing and a device IPA/archive; decide and verify Windows Authenticode or Store distribution. Never commit signing secrets.
9. **Store and device acceptance:** complete clean-device install/upgrade, accessibility, localization, offline/network failure, performance, backup/deletion and store metadata checks.

## Current product scope boundary

Do not advertise features as shipped unless they are merged and tested. In particular, automated tasmee/Tajweed scoring, family/community groups, cloud sync, donations, and unlicensed offline recitation bundles are not approved for the first public release.

## Related tracking

- PR #36 — merged privacy draft and release acceptance checklist.
- PR #37 — historical integrated Quran/audio/memorization candidate; closed without merge. Its branch is not part of `main`.
- Issue #21 — public release readiness master checklist.
- Issue #26 — Mushaf ordering and 604-page integrity / physical QA.
- Issue #31 — standalone basmala behavior.
- Issue #34 — Arabic word-by-word meaning rights and alignment.
- Issue #4 — recitation audio licensing.
- Issue #23 — privacy disclosures, source/license screen and removal of stale test download links.
- PR #13 / issue #6 — local recording foundation only; not an ASR/tasmee engine.

**Release rule:** no APK/EXE/IPA handoff or public release until the integration is merged after exact-head CI, rights and privacy gates are closed, physical-device QA passes, and production signing is verified.

## 2026-11-28 historical follow-up — evidence-based gate status

- PR #37 branch synchronization: completed with merge commit `d4b7d9030c6abd66e2c6730073b227d54d218da9`; the branch was 33 commits ahead and zero behind current main. Subsequent documentation/privacy commits are on the same candidate branch. It remains Draft.
- Exact-head CI for synchronized commit `d4b7d9030c6abd66e2c6730073b227d54d218da9`: run `46157672886`. Tanzil acquisition and Flutter format/analyze/tests passed; platform build jobs were still running at the last inspection. Later commits require their own exact-head CI.
- Quran JSON integrity: complete 1,772,310-character blobs from main and the candidate branch were parsed and compared. The only JSON field difference was `manifest.retrievedAtUtc`; canonical Quran payload and embedded metadata hash were identical.
- QCF asset review: repository tree inspection found 604 QCF Tajweed font files, three other TTF files and one banner, but only a root MIT code license and no per-asset provenance/rights mapping. Public redistribution remains BLOCKED until exact official asset provenance is demonstrated or the assets are replaced with direct official downloads. See `docs/content-reviews/qcf-assets.md`.
- Audio rights: AlQuran Cloud terms (checked 2026-11-28) permit streaming, embedding and downloading for personal/educational use; reciters retain copyright and may request removal in commercial products. Athaar may use only within this non-commercial personal/educational scope for now; no installer bundling, re-hosting, commercial use or model training. See `docs/content-reviews/recitations.md`.
- Audio QA: automated store tests cover mocked HTTP download, bitrate fallback, empty responses, path validation and deletion. They do not prove MP3 decoding or real playback, offline restart, background, lock-screen, Bluetooth, audio focus, or device-specific behavior. Physical QA remains NOT RUN. See `docs/qa/audio-device-test-plan.md`.
- ASR/tasmee: no ASR engine is integrated. The candidate model card publishes metrics, but Athaar has not reproduced them. Dataset rights and a complete speaker-disjoint full-ayah benchmark remain unresolved; do not ship or label it as tasmee.
- Privacy: source-code data-flow review confirms that opening the study screen automatically fetches tafsir, translation catalogue/default translation, and reciter catalogue. Play/download actions trigger further provider requests. Local notes/progress are not included in these requests. Android INTERNET is present; no microphone permission was found in the inspected Android manifest or iOS Info.plist. The in-app settings disclosure has been corrected on the candidate. Public policy/legal approval remains blocked by missing operator details and external review.


## Official Mushaf source and rights follow-up — 2026-11-28

- Verified the King Fahd Complex official Hafs digital vector edition and its published worldwide permission for use in computer programs: https://qurancomplex.gov.sa/mushaf-printing
- Official source SHA-256 recorded in `docs/content-reviews/qcf-assets.md`: `C2FA8D93A7C4F689B58EB32756E1AE56CD1B7CE4826F63E09723BE8B092224FB`.
- The official computer-publishing application/font catalogue are documented as source references, not treated as a ready-to-integrate Flutter asset bundle.
- Existing `qcf_quran_plus` embedded files remain blocked until exact asset provenance is proven or they are replaced through a separately engineered official-source renderer.
- A request for written clarification and scientific/technical review is prepared; no approval has been received yet.
