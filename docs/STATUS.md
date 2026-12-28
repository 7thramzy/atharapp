# Athaar project status

**Last refreshed:** 2026-12-28  
**Main commit at refresh:** `1d09f4e79853844aff5d1a9c4becbe34ee9eb71d`  
**Phase:** release-readiness reconciliation, exact-head CI, content-rights review, and physical-device acceptance.  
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

## Current integration work (rechecked 2026-12-28)

- **Open pull requests:** none at the time of this refresh.
- **Latest merged feature:** PR #105, premium connected Mushaf reader and offline Tasmi experience, merged 2026-12-15 (merge commit `9e9abe0674c85a8b9bfa438697e0b633d8a243cf`).
- **Recent merged work:** #93 offline-first Android/iOS with admin broadcasts; #96 offline reciter catalogue cache; #98 explicit tafsir/translation downloads; #99 licensed Amiri Quran + Tanzil renderer; #100 navigation/download hub; #101 live word-by-word Tasmi; #102 memorization, mistakes and spaced review; #103 separate basmala rendering; #104 standalone offline text reader; #105 premium Mushaf/Tasmi experience.
- **Open release issue:** #21. The old checklist still contains pre-#99 QCF assumptions and pre-#105 Tasmi wording; use the current audit at `docs/qa/release-readiness-audit.md`.
- **Open backup issue:** #67. Main already contains a versioned SHA-256 JSON backup service, transactional restore, wipe/reset, and round-trip/integrity tests (including recitation/review data). The current screen still relies on copy/share-text and paste-from-clipboard; file-based import/export and a pre-restore preview/merge choice are not evidenced. Issue #67 remains open for those UX and acceptance gaps plus physical-device validation.
- **Current main CI:** Flutter CI run #2223 completed successfully for exact main SHA `1d09f4e` on 2026-12-15. The new documentation PR #106 has its own Flutter CI run #2234 queued; review that exact PR-head run before merging.
- **Branch protection:** GitHub reports `main` as not protected. The project workflow still requires PR review and exact-head checks operationally; protection rules should be enabled by the repository owner.
- **Admin notification dispatcher:** scheduled run #89 failed on 2026-12-28 because Firestore requires the composite index for `notificationCampaigns(status, scheduledFor)`. The index is already declared in `firestore.indexes.json`; deploy the declared indexes to the configured Firebase project `qrcode-4be6b` and rerun the dispatcher. Until then, scheduled admin broadcasts are not operationally verified.

The following are historical snapshots, not current active PRs: PRs #50–#56 and the older #13/#24/#43 workstreams. Recheck each issue and current-main implementation before assigning new work.

## Build and release evidence

- Latest main head at this refresh: `1d09f4e79853844aff5d1a9c4becbe34ee9eb71d` (2026-12-15).
- GitHub Actions Flutter CI run #2224 for this exact head was **queued** at 2026-12-28 19:22 UTC. Do not claim the head is green until its run completes and required jobs are reviewed.
- The earlier ARM64 Android test APK at `7f2420f` is a debug/test-signed artifact, not a Play Store production build; it is not evidence of a current signed release candidate.
- Android/Windows production signing requires owner-managed credentials/certificates. No production-signed package is verified in this refresh.
- iOS App Store/TestFlight signing and Apple certificates/profiles are not verified as configured. Windows installer signing is also not verified.
- No physical-device QA evidence was supplied for Mushaf rendering, microphone/Tasmi, background audio, notifications, backup/restore, or clean install/upgrade in this refresh.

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


## Reconciliation notes — 2026-12-28

- PR #99 replaced the QCF page renderer/package with an Athaar-owned reflowable Tanzil text renderer using Amiri Quran Regular 1.003 under SIL OFL 1.1. The resulting 604 groups are logical/reflowable text pages, **not** a claim of reproducing the printed Madinah Mushaf line layout. The old QCF-package blocker in the content register should be reconciled against the current dependency/assets before release; do not treat the old QCF checklist as current implementation truth.
- PR #105 adds the connected Mushaf presentation, offline text-alignment Tasmi flow, verse-completion quiz, and session report. The result is not a Tajweed or makharij grade. Physical-device validation remains outstanding.
- Main already includes the core versioned JSON backup/restore service and tests. Issue #67 remains open because the current screen uses text copy/share and clipboard paste rather than a proper file save/import flow, and there is no evidenced pre-restore preview/merge choice. Keep file/storage permissions and device acceptance open.
- OpenDua v0.0.4 is integrated as a local catalogue, but entries remain unreviewed pending qualified scholarly review; technical import is not scholarly approval.
- Al-Jami' Al-Wajiz is the currently rights-cleared tafsir pack for verbatim distribution under its recorded CC BY-ND 4.0 conditions. Other editions remain blocked unless their exact rights are cleared.
