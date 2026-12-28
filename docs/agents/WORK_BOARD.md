# Parallel agent work board

**Coordinator:** project owner / integration lead  
**Board rule:** only the coordinator edits this shared file. Agents claim work on the corresponding GitHub issue and maintain a unique handoff file.

## Current active work (reconciled 2026-12-28)

| ID | GitHub issue | Workstream | Status | Owner | Branch / reserved paths | Dependencies |
|---|---|---|---|---|---|---|
| REL-21 | [#21 Public release readiness](https://github.com/7thramzy/atharapp/issues/21) | Refresh release evidence and unblock the first safe public candidate | REVIEW — PR #106 open | Integration coordinator | agent/integration/21-release-readiness-refresh; `docs/STATUS.md`, `docs/agents/WORK_BOARD.md`, `docs/qa/release-readiness-audit.md`, `docs/agents/handoffs/issue-21.md` | Current main `1d09f4e`; exact-head CI and physical-device/content-rights gates |
| SRC-A | [#2 Quran text and Mushaf fonts](https://github.com/7thramzy/atharapp/issues/2) | Rights dossier for exact Quran text and UI/script fonts | READY — verify issue state before claiming | Unclaimed | docs/content-reviews/quran-text.md; docs/content-reviews/mushaf-fonts.md | Current renderer uses Tanzil + Amiri Quran; reconcile old QCF notes |
| SRC-B | [#3 Tafsir and translations](https://github.com/7thramzy/atharapp/issues/3) | Exact-resource licenses for tafsir and translations | OPEN / REVIEW | Unclaimed | docs/content-reviews/tafsir-translations.md | Preserve Al-Jami' Al-Wajiz rights boundary; review every other edition separately |
| SRC-C | [#4 Recitations and audio](https://github.com/7thramzy/atharapp/issues/4) | Provider and per-reciter rights for streaming/download/offline use | OPEN / REVIEW | Unclaimed | docs/content-reviews/recitations.md | No rehosting/bundling; validate current provider terms |

## Original foundation planning snapshot (historical; reconcile before new assignment)

| ID | GitHub issue | Workstream | Status | Owner | Branch / reserved paths | Dependencies |
|---|---|---|---|---|---|---|
| M1 | [#1 Application shell](https://github.com/7thramzy/atharapp/issues/1) | Flutter shell, Arabic RTL, design tokens, Riverpod, Drift bootstrap, CI | ACTIVE | Integration lead | agent/integration/1-flutter-shell; app bootstrap, pubspec, localization, router, Drift root, CI, tests | None |
| SRC-A | [#2 Quran text and Mushaf fonts](https://github.com/7thramzy/atharapp/issues/2) | Rights dossier for Tanzil and official Mushaf/UI fonts | READY | Unclaimed | docs/content-reviews/quran-text.md; docs/content-reviews/mushaf-fonts.md | None |
| SRC-B | [#3 Tafsir and translations](https://github.com/7thramzy/atharapp/issues/3) | Exact-resource licenses for tafsir and translations | READY | Unclaimed | docs/content-reviews/tafsir-translations.md | None |
| SRC-C | [#4 Recitations and audio](https://github.com/7thramzy/atharapp/issues/4) | Provider and per-reciter rights for streaming/download/offline use | READY | Unclaimed | docs/content-reviews/recitations.md | None |

## Long-range workstreams (planning baseline; several now implemented on main)

| ID | Workstream | Status | Proposed owner | Reserved paths | Dependency |
|---|---|---|---|---|---|
| M2-QDB | Quran dataset importer, version manifest, integrity tests | PLANNED | Quran data agent | tooling/content/quran/**; dataset import tests | M1 + SRC-A approved |
| M2-QUI | Quran reader, surah navigation, search, bookmarks, notes | PLANNED | Quran feature agent | lib/features/quran/**; feature-local tests | M1 + DB contract |
| M3-ADH | Adhkar catalog, counter, local reminders | PLANNED | Adhkar feature agent | lib/features/adhkar/**; feature-local tests | M1 + approved adhkar sources |
| M3-MEM | Memorization sessions and revision progress | PLANNED | Learning feature agent | lib/features/memorization/**; feature-local tests | M1 + DB contract |
| M3-IMPACT | Private personal impact summary | PLANNED | Profile/impact agent | lib/features/personal_impact/** | M2-QUI + M3-MEM |
| M4-AUDIO | Audio capture and recitation-assessment research | BLOCKED | Audio research agent | docs/audio-evaluation/**; later lib/features/audio_assessment/** | SRC-C rights + labelled evaluation protocol |
| M5-REFLECT | Source-grounded reflections and human review | PLANNED | Content/review agent | lib/features/reflections/**; review fixtures | Approved tafsir/reference sources |
| M6-COMM | Mentorship, safe groups and initiatives | PLANNED | Community agent | lib/features/mentorship/**; communities/**; initiatives/** | Auth/sync design + safeguarding review |
| M7-DON | Donation system and financial controls | BLOCKED | Financial systems lead | docs/finance/**; future backend module | Legal operator + provider eligibility + ledger design |
| QUR-BAS | [#31](https://github.com/7thramzy/atharapp/issues/31) | Basmala presentation in Hafs and local Quran text surfaces | ACTIVE | Integration lead | fix/quran-basmala-display-main; `lib/features/quran/presentation/hafs_mushaf_screen.dart`, `lib/features/mvp/presentation/mvp_screens.dart` (if required), `test/quran/surah_basmala_header_test.dart`, `test/quran/hafs_basmala_rendering_test.dart` | Tanzil source unchanged; exact-head Android + iOS CI |

## Reservation protocol

1. Agent comments on its issue with agent ID, branch, exact paths, and base commit.
2. Coordinator checks for conflicts and sets the board row to ACTIVE with owner and branch.
3. Agent works only on its reserved paths.
4. Agent opens a PR and adds its handoff file.
5. Coordinator sets the row to REVIEW, verifies checks, then MERGED or BLOCKED.
6. After merge, coordinator updates the project status and frees paths.

## Current coordination notes

- M1 and SRC-A/SRC-B/SRC-C are independent and may run in parallel.
- Research agents must not edit docs/CONTENT_SOURCES.md, README.md, docs/STATUS.md, AGENTS.md, or the board. They deliver separate dossiers; the coordinator reconciles approved results into the shared registry.
- The database owner is the sole editor of database root/schema/migration files.
- The integration lead is the sole editor of shared package/config/router files unless a reservation explicitly transfers ownership.
- No agent is considered active until a claim is recorded on its GitHub issue.


## 2026-12-02 — Archived first-release programme snapshot (not current PR status)

The project owner has approved maximum offline-first behavior and completion of all agreed features before the first public release. The coordinator owns this programme and tracks execution against:

- `docs/qa/offline-complete-first-release-plan.md`
- `docs/qa/offline-first-acceptance-test-plan.md`

### Historical integration PR snapshot (rechecked 2026-12-02; no longer current)

| PR | Workstream | Status | Reserved paths / immediate gate |
|---|---|---|---|
| #50 | Adhkar bundled catalogue | REVIEW BLOCKED | `assets/content/adhkar/**`, `lib/features/adhkar/**`, tests; resolve stable-ID duplicate risk and exclude unrelated Quran assets |
| #51 | Audio download integrity/lifecycle | REVIEW BLOCKED | `lib/features/quran_study/**`, audio tests; validate HTTP 206 Content-Range and exclude unrelated Quran assets |
| #52 | Offline startup and Drift migration QA | CI IN PROGRESS | `lib/main.dart`, `lib/core/database/app_database.dart`, offline/migration tests; await all platform jobs |
| #53 | Accessibility | CI RETRY REQUIRED | `lib/core/design_system/**`, home/settings and accessibility tests; retry Android job after external HTTP 500 fetching sqlite3 binary |
| #54 | Release readiness audit | REVIEW BLOCKED | `docs/qa/release-readiness-audit.md`, handoff; remove generated Quran manifest/payload from diff |
| #55 | Share-card rendering tests | CI IN PROGRESS | `test/sharing/**`; await Android/iOS jobs and physical sharing QA |
| #56 | Points idempotency tests | CI IN PROGRESS | `test/core/database/activity_points_idempotency_test.dart`; await Android/Windows/iOS jobs |

Do not merge these PRs automatically. Each needs clean scope, resolved review comments, exact-head required CI, and explicit owner approval.

### Release programme workstreams — reconcile against 2026-12-28 audit

| ID | Workstream | Status | Dependency / exit gate |
|---|---|---|---|
| REL-01 | Rights-cleared offline content inventory | BLOCKED / RESEARCH | Exact per-resource offline redistribution rights and attribution |
| REL-02 | First-launch airplane-mode baseline | ACTIVE | Approved bundled assets and no mandatory network bootstrap |
| REL-03 | Quran/Mushaf 604-page integrity and visual QA | BLOCKED / QA | Source integrity, renderer asset rights, human + physical-device checks |
| REL-04 | Full adhkar catalogue and duplicate-safe seeding | REVIEW BLOCKED | PR #50 fixes + full catalogue mapping + scholarly review state |
| REL-05 | Tafsir, translations, Arabic word meanings offline | BLOCKED / RIGHTS | Exact edition licences and qualified content review |
| REL-05A | Compact default tafsir selection and rights/coverage gate | BLOCKED / RIGHTS + DATA | Issue #61; Al-Muyassar needs King Fahd Complex permission; Jalalayn has known missing ayah commentary and needs dump validation |
| REL-05B | Optional offline tafsir pack store and 6,236-ayah validator | PR #64 OPEN / CI QUEUED | Issue #63; private storage, SHA/gzip/schema checks, withdrawal cleanup; Python coverage validator and tests; no payload bundled |
| REL-06 | Audio download/background/offline playback | REVIEW BLOCKED | PR #51 Content-Range fix + physical-device audio matrix |
| REL-07 | Offline Tasmi and model validation | BLOCKED / RESEARCH | Model/data rights, human-labelled benchmark, device performance |
| REL-08 | Sharing, achievements, points | CI IN PROGRESS | PR #55/#56 + Arabic image and end-to-end tests |
| REL-09 | Local reminders and admin announcements | PLANNED | Local scheduling offline; remote push/cache behavior online/offline |
| REL-10 | Accessibility, backup, privacy | IN PROGRESS | PR #53 retry + backup/deletion/privacy acceptance |
| REL-11 | Signed Android/Windows/iOS release candidates | BLOCKED | Secrets/accounts, signed artifacts, checksums, device/store QA |

Only the coordinator may update this board. Agents must claim a GitHub issue and reserve paths before starting new work. Shared database, app bootstrap, design-system, dependency, workflow, source-register, status, and board files remain single-owner paths.


## 2026-12-28 — Current integration reconciliation

- Current main: `1d09f4e79853844aff5d1a9c4becbe34ee9eb71d`; no open PRs were returned by the repository query.
- Latest feature merge is PR #105 (2026-12-15). PRs #93, #96, #98, #99, #100, #101, #102, #103, #104 and #105 are merged.
- The prior M1 shell and QUR-BAS basmala rows are no longer active tasks: M1 is on main; the basmala fix is merged in #103.
- Do not revive the stale `agent/qa/offline-first-audit`, `feat/backup/local-user-data-backup`, `agent/accessibility/reading-a11y-audit`, `agent/tafsir/63-offline-pack-store-main-rebased`, or `agent/ux/persistent-accessible-text-scaling` branches as merge candidates. They are 114–136 commits behind main and touch database/bootstrap/design-system/settings paths. Re-implement or cherry-pick only reviewed, isolated changes on a fresh branch after the owning issue and file reservations are confirmed.
- Issue #67 (local user-data backup/export/restore/reset) remains open. Main already contains the JSON backup service, transactional restore, wipe/reset and regression tests. Issue #67 remains open for file-based save/import, pre-restore preview/merge choice, complete rollback/corruption coverage and physical-device acceptance.
- The latest main CI run #2224 was queued when checked; update this board only after exact-head results are available.
- Main branch protection is disabled in GitHub at this check; owner action is required to enable required PR review/status checks.
