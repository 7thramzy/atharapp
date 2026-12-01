# Athaar project status

**Last verified:** 2026-11-28  
**Default branch:** `main`  
**Current phase:** Integration and release-gate closure. Core local-first Flutter workflows are on `main`; the latest Quran/audio/memorization integration is under review in PR #37 and is not yet merged.

## Completed on main

- Flutter foundation, Arabic-first UI, Riverpod, GoRouter, Drift/SQLite and local-first workflows.
- Reader/search/bookmark/note/import foundation and local adhkar/memorization/personal-impact workflows.
- Drift schema v2 and migration coverage.
- PR #36 merged: privacy-policy draft and release acceptance checklist. The privacy policy is an internal draft only; it is not published or legally approved.
- Official Tanzil Uthmani v1.1 source acquisition/provenance work is maintained with a source manifest. Canonical Quran payload must remain verbatim.

## Current integration candidate — PR #37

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
- PR #37 — current integrated Quran/audio/memorization candidate; Draft, exact-head CI blocked by `action_required`.
- Issue #21 — public release readiness master checklist.
- Issue #26 — Mushaf ordering and 604-page integrity / physical QA.
- Issue #31 — standalone basmala behavior.
- Issue #34 — Arabic word-by-word meaning rights and alignment.
- Issue #4 — recitation audio licensing.
- Issue #23 — privacy disclosures, source/license screen and removal of stale test download links.
- PR #13 / issue #6 — local recording foundation only; not an ASR/tasmee engine.

**Release rule:** no APK/EXE/IPA handoff or public release until the integration is merged after exact-head CI, rights and privacy gates are closed, physical-device QA passes, and production signing is verified.

## 2026-11-28 follow-up — evidence-based gate status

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


## 2026-12-02 — Owner-approved release direction and live PR recheck

**Current release direction:** maximum offline-first and all agreed product features completed before the first public release. The detailed plan is `docs/qa/offline-complete-first-release-plan.md`; the acceptance matrix is `docs/qa/offline-first-acceptance-test-plan.md`.

### Current PR state observed on 2026-12-02

| PR | Current head (short) | State / latest observed CI | Required next action |
|---|---|---|---|
| #50 Adhkar catalogue | `09e82cf` | Open; workflow conclusion `action_required`, no jobs returned | Resolve bundled/remote OpenDua duplicate identity; add regression test for importing both datasets; remove unrelated Quran manifest/payload changes |
| #51 Audio download hardening | `388ab8a` | Open; workflow conclusion `action_required`, no jobs returned | Validate HTTP 206 `Content-Range` start/end/total before append; test missing/malformed/wrong offset; remove unrelated Quran manifest/payload changes |
| #52 Offline startup/migrations | `4d566da` | Open; format/analyze/test success; Web success; Android and Windows in progress; iOS queued at last inspection | Wait for exact-head platform jobs; review first-launch offline test and migration evidence |
| #53 Accessibility | `5991f1e` | Open; format/analyze/test, Windows, iOS, Web success; Android job failed | Failure log shows sqlite3 precompiled Android library download returned HTTP 500 from GitHub Releases; retry exact-head build and verify no code-related failure |
| #54 Release audit | `e52a421` | Open; workflow conclusion `action_required`, no jobs returned | Remove unrelated Quran manifest/payload changes; keep audit diff documentation-only |
| #55 Share-card PNG tests | `cfc9f7d` | Open; format/analyze/test, Windows and Web success; Android in progress; iOS queued | Await exact-head platform results; tests do not replace device sharing QA |
| #56 Points idempotency tests | `1708eb3` | Open; format/analyze/test and Web success; Android/Windows in progress; iOS queued | Await exact-head platform results and review point rules against product specification |

All seven PRs were observed open and unmerged at inspection time. No merge was performed. PR workflow runs marked `action_required` with no job details are unresolved; do not assume they passed or infer the reason. CI does not replace physical-device verification.

### Confirmed review blockers

- #50: current diff still contains the bundled 103-entry OpenDua seed alongside the existing full-catalogue importer with a separate ID namespace. A text-only deduplication strategy is not sufficient where source variations are meaningful; use stable source-entry/variation/dua mapping and a regression test preserving user progress.
- #51: current diff does not validate `Content-Range` for HTTP 206 resume responses. Do not append bytes from an unverified range.
- #50, #51, and #54: current diffs include generated Quran source manifest/payload paths unrelated to their stated scope. Remove them or provide exact canonical before/after SHA-256 evidence and an explicit reason; Quran payload must not drift as a side effect of CI source acquisition.
- #53: Android build failed while fetching `libsqlite3.arm64.android.so` from GitHub Releases with HTTP 500. Retry before classifying as a code defect or accepting the PR.

### Environment and release truth

Flutter/Dart is not installed in the Windows worktree used for this coordination session; validation is through GitHub Actions. CI test success is not physical-device QA. No PR has been merged and no production-signed release artifact has been established by this update.
