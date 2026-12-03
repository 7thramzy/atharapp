# Athaar project status

**Last refreshed:** 2026-12-04  
**Main commit at refresh:** `482d318599fa97f1ad537e40e70b002daadc860b`  
**Phase:** feature integration, exact-head CI, content-rights review, and physical-device acceptance.  
**Release status:** test builds only; not a public/store release candidate.

## Product and architecture

Athaar is an Arabic-first, offline-first Islamic reading and learning app. The local foundation uses Flutter 3.50, Riverpod, GoRouter, Material 3, and Drift/SQLite. The owner has now selected a stricter first-release scope: Android and iOS together, no user accounts, no cloud user-data storage, no cloud backup, and no cross-device sync. Drift/SQLite remains the sole source of truth. Optional reference downloads may be user-initiated and cached locally, but core workflows must function without a network.

The approved maximum-offline first-release plan is documented in `docs/OFFLINE_FIRST_RELEASE_PLAN.md`. The approved product audit and execution plan is in `docs/engineering/APPROVED_PRODUCT_AUDIT_AND_EXECUTION_PLAN.md`. UX and component-driven design guidance is in `docs/PRODUCT_UX_AND_ENGAGEMENT_ROADMAP_AR.md`.

## Newly approved release constraints (implementation in progress)

- Android and iOS launch together; neither platform is deferred.
- No ordinary-user accounts (including anonymous identities), remote user profiles, cloud data store, sync, or cloud backup; admin-only sign-in is isolated to campaign management.
- Local reminders stay on-device. Optional admin broadcasts use FCM topic subscription; ordinary users have no Auth identity or Firestore profile.
- PR #93 now restores FCM topic broadcasts, the admin campaign console, Firestore campaign rules, and the scheduled GitHub Actions dispatcher without anonymous end-user identities; exact-head CI and device validation are pending.
- Optional online reference/audio downloads must be user-initiated, clearly disclosed, cached locally, and never upload personal activity.

## Completed and merged on main

- **CI foundation:** #79; generated Quran source assets are no longer allowed to leak into unrelated feature PRs, and tafsir validation jobs are wired into CI.
- **Integration lifecycle:** #81; backup, reminders, content manifest, and admin notification lifecycle integration.
- **Offline tafsir storage:** #83; rights-gated pack storage, validation, and regression tests.
- **Sharing and tasmi points:** #77; Arabic ayah sharing and idempotent tasmi achievement points. Drift schema v4 preserves prior activity data and permits the tasmi event type.
- **Offline adhkar library:** #82; curated local catalogue and regression tests.
- **Background audio and offline resume:** #80; app-scoped Quran player, Android/iOS media-session setup, interruption/noisy-route handling, bitrate-safe resumable downloads, and user cancellation. Exact-head CI passed on #80 before merge; physical-device audio acceptance remains open.
- **Arabic word-by-word rights review:** #85; confirms that no reviewed/licensed Arabic lexical-meaning dataset is approved yet. Keep the feature blocked until exact edition rights and alignment are verified.
- **Offline-first release plan:** #86.
- **Arabic UX and engagement roadmap:** #87.

The following older PRs were closed as superseded after their relevant files/features were verified on main or ported to current-main PRs: #14, #27, #28, #45, #47, #57, #69, #71, #73, and #76. Their closure does not mean every broader product/release gate is complete.

## Active integration work

| PR | Work | Current gate |
| #93 | Offline-first Android/iOS launch with admin push | Local-only user data plus optional FCM topic broadcasts and admin campaign console; restoration CI and device acceptance pending |
|---|---|---|
| #84 | Adaptive Android launcher icons | Rebased onto current main; icon generation, transparency/XML validation, and platform builds running |
| #88 | Approved product audit/execution plan | Documentation and agent-reading-list update; CI running |
| #89 | Complete QCF/Hafs 604-page mapping integrity test | CI running; physical visual QA remains separate |
| #13 | Private local voice recording | Old branch is divergent; needs a current-main rebase and exact-head review before merge |
| #24 | Legacy release-readiness bundle | Stale/diverged; its audio/icon/page-map scope is being superseded by #80, #84, and #89 plus current main release workflows. Do not merge the old branch as-is |
| #43 | TajweedFormer V4 experiment | Blocked on owner-provisioned SDK credentials/signing and device evaluation. Not an approved production tasmi engine; do not claim Tajweed scoring |

## Build and release evidence

- The test-release workflow now uses a unique tag per main commit, avoiding collisions with an existing release tag.
- A universal Android test APK was built and verified from commit `7f2420f51959c0eaf8f6fc2ec0c9003afe23e429`; it is test/debug-signed, not a Play Store production build.
- The test-release workflow now publishes an ARM64-only APK to avoid carrying unused ABIs. A fresh build for the post-#80 main commit `482d318599fa97f1ad537e40e70b002daadc860b` is pending CI at this refresh.
- Flutter CI for the latest main changes is still running. Do not describe the current main head as fully green until the latest run completes, including iOS, Android, Windows, and Web.
- Android and Windows production signing workflows are manual-only. Production signing requires owner-managed secrets/certificates; no secrets are committed. An iOS App Store/TestFlight signing workflow and Apple certificates/profiles are not configured. No production-signed package is claimed.

## Content and release blockers

1. **Quran/Mushaf:** preserve Tanzil Uthmani v1.1 verbatim. QCF package code licensing does not automatically clear its embedded fonts/page assets; exact provenance or a rights-cleared replacement is still required. Automated page-map integrity and physical visual review are separate gates.
2. **Adhkar:** the bundled seed currently contains only Ayat al-Kursi and the three Quls for morning/evening; it is not a complete Sunnah adhkar collection. OpenDua v0.0.4 is a candidate, not bundled; schema extension, checksum acquisition, qualified Arabic/source review, and redistribution approval remain release gates.
3. **Tafsir/translations/word meanings:** the offline pack store is implemented, but no unapproved corpus may be bundled. No verified Arabic word-by-word lexical dataset is approved; do not invent or AI-generate glosses.
4. **Audio:** recitations remain subject to recording-level rights. No audio is bundled or re-hosted without explicit permission. Background playback requires physical-device validation.
5. **Tasmi:** speech recognition output is not a Tajweed verdict. Any model requires a rights-cleared benchmark, reliable alignment, uncertainty handling, and human/device evaluation.
6. **Privacy and user data:** complete public privacy disclosures and validate backup/export/restore/deletion on real devices.
7. **Production release:** finish clean-install/upgrade/offline acceptance, Android/Windows/iOS signing, store metadata, support details, and owner approval.

## Definition of done

A feature is complete only when it is merged into main, the exact relevant CI checks pass, content rights and provenance are documented where applicable, offline behavior is tested where promised, user data is preserved, and physical-device acceptance is recorded for audio, Quran rendering, notifications, and installation. CI alone is not proof of device-level correctness.

**Overall status:** the app has a substantially integrated offline-first foundation and several core features merged. It is still in integration and release-readiness QA, not ready for a public store launch.
