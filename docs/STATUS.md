# Athaar project status

**Last verified:** 2026-12-02  
**Default branch:** `main`  
**Reference main commit before this status refresh:** `77ebdfe0a042fa28f8784eb91e401d33cc68ea61`  
**Current phase:** Integration, rights review, offline acceptance and platform QA. The owner selected a complete, maximum-offline first release; this is not yet a public-release candidate.

## Product direction

Athaar is an independent Arabic-first Islamic learning and personal worship app. Its core combines Quran reading and study, adhkar, memorization, recitation support, private progress and optional sharing. The local app remains useful without an account or network. Mentorship, communities, initiatives and donations are later modules with separate safeguarding, legal, moderation and privacy gates.

The detailed Arabic project proposal and progress report is in [PROJECT_PROPOSAL_AND_PROGRESS_AR.md](PROJECT_PROPOSAL_AND_PROGRESS_AR.md). The accepted first-release scope and acceptance matrix are in [offline-complete-first-release-plan.md](qa/offline-complete-first-release-plan.md) and [offline-first-acceptance-test-plan.md](qa/offline-first-acceptance-test-plan.md). The UX and engagement planning proposal is in [PRODUCT_UX_AND_ENGAGEMENT_ROADMAP_AR.md](PRODUCT_UX_AND_ENGAGEMENT_ROADMAP_AR.md).

## Completed on main

- Flutter 3.50.0, Riverpod, GoRouter, Material 3, Arabic-first RTL, Drift/SQLite and local-first data architecture.
- Reader, search, bookmarks, notes, last-read position and local personal activity foundations.
- Tanzil Uthmani v1.1 acquisition/provenance in CI; the build validator reports 114 surahs and 6,236 ayahs and preserves the source notice.
- Local app settings persistence and migration coverage.
- Accessibility improvements for contrast, RTL, text scaling foundations and screen-reader semantics (#53).
- Audio download integrity and playback lifecycle hardening (#51).
- Offline reopen/settings persistence and deferred remote adhkar sync (#52).
- Arabic share-card and idempotent activity-points regression tests (#55, #56).
- Offline-first complete-release plan and acceptance test plan (#58).
- Content rights/source reviews (#46, #60, #62).
- Platform release-readiness audit documentation (#54).
- Settings navigation labels updated to «الحفظ» and «الإعدادات» in commit `3c19c21`.

## CI evidence from merged feature PRs

PR #51 and PR #52 passed Flutter analysis/tests, Android, Windows, Web and unsigned iOS Simulator builds before merge. The build workflows can produce test artifacts; this does not prove physical-device acceptance, production signing or store readiness.

A Vercel preview build is being generated from the updated main branch. It must be checked as READY before the preview URL is shared as the current test build.

## Open integration work

- **#49 app-wide text scaling:** rebased onto current main while preserving accessibility and navigation changes. Exact-head CI is running; do not merge until all required jobs pass.
- **#50 adhkar catalogue:** OpenDua v0.0.4 category/content integration and tests are present on the branch. Entries remain unreviewed; independent scholarly/source review and a same-category matching regression are required before merge.
- **#72 offline tafsir pack store:** the rebased branch is based on current `main` and adds a rights-gated private pack store plus Dart/Python validation for the official dump format and 6,236 Hafs coordinates. Exact-head CI run `46868542171` ended `action_required` with zero jobs, so no tests or builds ran. No real tafsir payload has been rights-cleared, downloaded, hashed or coverage-verified; the Dart/Python test commands still need to be enabled in CI (#65).
- **#43 TajweedFormer:** still Draft and 22 commits behind current `main` at the latest comparison. Run `46863069240` on head `34f9019a` passed format/analyze/tests, Android, Windows and Web; the iOS Simulator job was cancelled, so the workflow was not fully green. Quran Lab key/signing/App Attest setup, scope cleanup, official reference semantics, rights review and physical-device evaluation remain open. It is not an approved production Tajweed judge.
- **#13 and #24 audio/release work:** open and broad; review separately for ownership, rights, signing and exact-head CI.
- **#14 adaptive icons:** open; exact-head CI and integration review remain outstanding.
- **#27 and #57 planning/docs branches:** older overlapping roadmap work; #58 is the accepted complete-release plan. Reconcile unique documentation before merging either.
- **#28, #29, #30, #33 and #35 Quran/audio/memorization branches:** open, with overlapping feature ownership and generated Quran asset noise. Reconcile into focused changes and require exact-head CI.
- **#45 and #47:** not merge-ready. #45 contains 33 paths across multiple features despite its rights-review title; #47 contains unrelated generated Quran source changes and still needs workflow review.

## Systemic CI issue

Issue #66 tracks the generic CI job committing canonical Quran source manifest/payload into unrelated agent branches. Canonical Quran data must be changed only by a dedicated, reviewed source-refresh workflow. Keep acquisition artifacts available for builds without injecting them into unrelated PR diffs.

Issue #65 tracks adding the tafsir-specific Dart and Python tests to CI.

## Release blockers

1. Complete independent scholarly review of adhkar text/source references.
2. Select and clear an exact offline tafsir edition; verify the real payload, SHA-256, schema and ayah coverage.
3. Complete Quran/Mushaf RTL, basmala, page-boundary and visual QA on physical devices; clear QCF font/page asset redistribution rights or replace them.
4. Complete physical Android/iOS audio tests: background, lock screen, Bluetooth, audio focus, interruption, force-stop, offline restart and downloaded playback.
5. Validate the local Tasmi model on a representative, rights-cleared benchmark. Speech recognition is not a Tajweed verdict; do not advertise automated Tajweed scoring.
6. Implement and test user-data backup/export/restore/deletion and local scheduled reminders.
7. Complete public privacy policy, operator/support details, actual data-flow disclosures and legal review.
8. Configure Android production signing and signed AAB, Apple signing/TestFlight archive, and Windows signing/distribution as selected.
9. Complete clean-install/upgrade, accessibility, offline-first acceptance and store metadata checks.

## Release rule

Do not call Athaar complete, publish a public release, or hand off a test artifact as a production build until the relevant feature is merged, exact-head CI passes, content rights are documented, and physical-device acceptance is complete. The current preview is for product testing only, not a store release.
