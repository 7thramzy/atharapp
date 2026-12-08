# Offline-First, Complete-Feature First Release Plan

**Decision date:** 2026-12-02  
**Product decision:** Maximum offline-first; complete the agreed Athaar feature set before the first public release.  
**Architecture baseline:** Flutter + Riverpod + Drift/SQLite. Drift remains the local source of truth. Supabase remains deferred until the local data model and synchronization contract are proven.

## 1. Binding product decisions

1. The first launch must not depend on a network connection for the core app, Quran reading, local search, bundled adhkar, local reminders, memorization records, settings, achievements, and locally generated share cards.
2. Every content resource that is legally permitted to be redistributed inside the application must be packaged or seeded locally before first use. The app must not require a first-online-launch import for approved bundled content.
3. A public URL, package MIT license, or provider API availability is not proof that its Quran text, page glyphs, tafsir, translation, audio recording, or model weights may be redistributed offline.
4. Where a provider permits only user-requested private downloads, preserve that restriction. Such a resource is available offline after the user downloads it; it must not be pre-bundled.
5. A feature is not complete merely because its screen exists or CI passes. It needs source/rights clearance where applicable, automated tests, offline behavior tests, and physical-device verification for hardware-dependent behavior.
6. Do not claim that a network-dependent capability works offline. Remote admin notifications and future cloud synchronization require connectivity; cache received content locally for later viewing.
7. No PR is merged automatically. Keep branch ownership, required reviews, exact-head CI, and the protected main branch rules.

## 2. Content distribution policy

Use these explicit delivery classes in code, manifests, About, and QA:

| Class | Meaning | Athaar rule |
|---|---|---|
| Bundled offline | Exact resource license/permission allows app redistribution | Include in the install package or deterministic local seed; first launch works in airplane mode |
| User-downloaded offline | Provider permits user-initiated private device caching/downloads only | Download explicitly, verify integrity, store privately, support retry and deletion; never bundle/re-host |
| Online with local cache | The service requires online access or refresh | Show clear offline state; cache only within the provider's terms |
| Blocked | Exact rights, source, or safety conditions are unresolved | Do not ship the resource; find a cleared alternative or keep the dependent feature blocked |

### Current source boundaries to preserve

- **Quran text:** Tanzil Uthmani v1.1 is approved for verbatim in-app use subject to unchanged text, attribution, source link, notice, manifest, and SHA-256 integrity. Keep search normalization separate from canonical text.
- **Adhkar:** OpenDua v0.0.4 is CC BY 4.0 with required attribution. Reconcile the 103-entry core seed with the full 267-entry / 132-chapter catalogue using stable source IDs and a deterministic exclusion/mapping strategy; do not create duplicate visible recitations. Preserve review status and do not invent hadith grading/takhrij. The full approved offline catalogue must be seeded locally, not fetched on first launch.
- **Tafsir:** Al-Jami' Al-Wajiz is downloaded once on first use from the author's immutable revision, verified against Git blob hashes, and stored in app-private storage for offline use. It is not bundled in the installer; the 6,228 available ayah records and 114 surah introductions are validated.
- **Translations:** The selected QuranEnc edition is downloaded as 114 original surah responses once per exact key/version, retained privately and reused offline. Preserve text, footnotes, publisher attribution and edition version; refresh when the publisher releases a new version.
- **Word-by-word:** No Arabic lexical dataset is currently approved for offline bundling. QAC's English gloss/morphology must not be presented as Arabic lexical meaning. Obtain a resource-specific license and qualified review for Arabic meanings; otherwise do not fabricate or generate the missing content.
- **Mushaf renderer:** The QCF package's MIT code license does not clear all embedded fonts/page-data. Resolve official asset provenance and rights or replace those assets with an officially sourced, rights-cleared renderer before public distribution.
- **Audio:** AlQuran Cloud / Islamic Network permits personal/educational user-requested streaming and private offline downloads under the recorded conditions. Do not pre-bundle MP3s, export/share them, re-host them, upload them, or use them for model training/evaluation. Offline audio means the user has downloaded the surah first.
- **ASR/Tasmi model:** Review the exact model, weights, token files, runtime, and training/evaluation data licenses separately. Bundle only if redistribution is expressly allowed and package-size/performance checks pass; otherwise offer a clearly disclosed first-time model download and verify offline inference after download.
- **UI fonts:** Cairo may be bundled under SIL OFL 1.1 with all required notices. Quran script fonts require their own exact asset clearance.

The shared `docs/CONTENT_SOURCES.md` remains the authoritative rights register. This plan does not override it.

## 3. First-release feature scope

All agreed user-facing features below are release requirements, not optional post-MVP enhancements.

### A. Quran and Mushaf
- Hafs Quran text, canonical source integrity, surah/ayah navigation, local search, bookmarks, notes, last-position persistence.
- Page-based 604-page Hafs Mushaf, page navigation, one/two-page layout if supported, word/ayah interaction, and correct RTL.
- Basmala displayed as a separate header where required; preserve Al-Fatihah and At-Tawbah exceptions. Surah-opening letters such as الم must not be miscounted as ayah records.
- Full page/ayah mapping and visual comparison against an approved reference. If QCF assets remain uncleared, do not distribute them; complete an official-source alternative.

### B. Tafsir, translations, and word meanings
- Per-ayah translation and tafsir with source/edition metadata, footnotes, and attribution.
- Offline access to every selected edition only after its exact license permits local bundling or download.
- Word-by-word alignment to canonical surah/ayah/word coordinates. Arabic meanings require a licensed lexical source and qualified review. Never substitute AI-generated religious content.

### C. Adhkar and awrad
- Complete approved offline catalogue, including morning/evening, after-prayer, sleep/waking, travel, masjid, food, and the remaining approved chapters/categories.
- Counters, repetition targets, favorites, progress, personal entries, and local reminders.
- Stable source IDs, no duplicate records after bundled seeding or later online catalogue refresh.
- Unreviewed entries remain visibly/structurally unreviewed until scholarly review is complete.

### D. Audio and memorization
- Reciter/edition selection, online streaming, explicit surah downloads, integrity checks, resumable downloads, deletion, and offline playback after download.
- Background playback, lock-screen controls, audio focus, interruptions, Bluetooth/headset behavior, playback speed, repeat/range controls, and word/ayah highlighting where technically supported.
- Complete offline Tasmi flow using an authorized local model: recording, transcription, ayah alignment, omission/repetition/substitution feedback, confidence/uncertainty, privacy-safe temporary recording lifecycle, and clear limits.
- Tajweed/makhارج scoring must not be claimed unless a separately validated and qualified-reviewed capability exists. Ambiguous recognition must be marked uncertain rather than falsely graded.

### E. Personal impact and sharing
- Reading, adhkar, and memorization activity history with transparent point rules.
- Idempotent points ledger: repeating the same qualifying activity must not inflate points while practice history remains accurate.
- Share a selected ayah as a polished Arabic image with optional licensed translation/tafsir, and share achievements/points only after explicit user action.
- Correct Arabic shaping, RTL layout, PNG output, and safe handling of long text.

### F. Notifications and reminders
- Local scheduled reminders must fire offline and survive restart/reboot where platform policy permits.
- Admin announcements are delivered when online (for example, push notifications); store received announcements locally for offline reading. Do not describe push delivery itself as offline.
- Permission education, opt-in controls, quiet hours, duplicate prevention, and failure handling.

### G. Settings, accessibility, privacy, and data safety
- Arabic/RTL and English/LTR, light/dark/system themes, persistent text scaling, accessible contrast, semantics, screen-reader labels, and responsive layouts.
- Local backup/restore for user-owned data, integrity validation, versioned export, and clear deletion/reset controls. Never include copyrighted content in a user backup unless its license permits it.
- Public privacy policy based on actual data flows, retention, permissions, support contact, deletion behavior, and legal review.
- About/source screen with exact resource versions, notices, licenses, attribution, and restrictions.

### H. Platforms and release operations
- Verified Android, Windows, and iOS build/install paths as applicable to the agreed product targets.
- Production signing and release artifacts; debug-signed CI APKs are test artifacts only.
- Version consistency, SHA-256 checksums, reproducible artifact naming, crash-free startup, upgrade/migration testing, store metadata, screenshots, and support channel.
- Web preview is a development/admin surface unless offline behavior and distribution are separately accepted.

### Explicitly not silently pulled into this first-release scope
Donations/financial transactions remain excluded under D-014 until legal operation, provider eligibility, verification, double-entry ledger, reconciliation, refund, and audit gates are met. Public communities/family sharing also require a separate authentication, safeguarding, moderation, and privacy decision. Do not add either merely to interpret “all features” broadly.

## 4. Execution phases and dependencies

| Phase | Work | Exit condition |
|---|---|---|
| P0 — Stabilize current PRs | Recheck #50–#56, resolve review blockers, ensure no unrelated Quran payload/manifest changes, require exact-head CI | Each PR has a clean diff, review resolution, passing required checks, and explicit owner approval |
| P1 — Rights and offline content inventory | Reconcile every shipped resource against `docs/CONTENT_SOURCES.md`; clear bundled vs user-download vs online vs blocked status | No unknown-license content enters the installer; all required offline content has a legal source or an approved replacement |
| P2 — First-launch offline foundation | Bundle approved seeds, remove mandatory network bootstrap, make import idempotent, test migrations/reopen | Clean install in airplane mode reaches home and core screens with all bundled content |
| P3 — Quran/Mushaf completion | Verify 604 pages, canonical text, RTL, basmala, opening letters, page/ayah mapping, visual QA | Automated integrity suite + human-reviewed sample + physical-device visual QA pass |
| P4 — Content experience | Complete adhkar, licensed translations/tafsir/word meanings and offline packs | All selected content is locally available according to its rights class; source/attribution shown correctly |
| P5 — Audio and Tasmi | Finish download integrity, background playback, offline playback, model rights, offline inference, human benchmark | Device QA passes; model and audio behavior accurately described; uncertain recognition never falsely scored |
| P6 — Learning, impact, sharing, reminders | Complete progress, points, share cards, local reminders, cached admin announcements | End-to-end tests pass; counters/points are idempotent; Arabic share output verified |
| P7 — Accessibility, backup, privacy | Close accessibility, backup/restore, deletion, policy, permission, security checks | Acceptance matrix passes on supported form factors; policy is published and reviewed |
| P8 — Release candidates | Signed platform builds, clean install/upgrade, checksums, store readiness | All required CI and physical-device gates pass; owner explicitly approves release |

## 5. Integration rules

- Keep main protected; one bounded issue/branch per owner; do not edit another agent's reserved paths.
- Shared files (`pubspec.yaml`, `pubspec.lock`, `lib/main.dart`, router, Drift root/schema/migrations, design system, localization, workflows, `docs/STATUS.md`, `docs/agents/WORK_BOARD.md`, and `docs/CONTENT_SOURCES.md`) require their designated owner.
- No PR merge without explicit project-owner approval, exact-head CI, review resolution, and clean diff.
- CI success is not physical-device verification. Record these separately.
- Never claim a feature is offline unless it passes an airplane-mode test for the exact delivery class.

## 6. Release definition of done

The first public release is ready only when:
1. Every agreed feature in section 3 is implemented and documented.
2. All resources have an approved rights record and required attribution.
3. A fresh install and restart pass the offline-first acceptance suite.
4. Quran content and Mushaf rendering pass integrity and physical visual QA.
5. Audio and Tasmi pass device tests and their rights/accuracy limitations are explicit.
6. All supported platform CI jobs and production signing gates pass.
7. Privacy, accessibility, backup/restore, deletion, and store requirements are closed.
8. The project owner reviews the evidence and explicitly authorizes release.


### Tafsir packaging policy — compact default + optional packs

Athaar will **not** bundle the entire tafsir catalogue. The installer should contain only one compact, approved Arabic tafsir. Two candidates have now been assessed:

- **Al-Tafsir al-Muyassar**, Quranpedia book 2012 (`tafsir-book-2012.json.gz`, 616 KB compressed), is the preferred product-fit because its official index lists all 114 surahs and its Al-Fatiha page shows explanations for ayahs 1:1–1:7 including the basmala. However, Quranpedia identifies King Fahd Complex as the rightsholder and its general data licence does not override contemporary/rightsholder rights. This candidate is **BLOCKED** for offline app distribution until explicit permission from the Complex is obtained.
- **Tafsir al-Jalalayn**, Quranpedia book 272 (`tafsir-book-272.json.gz`, 838 KB compressed), is a concise classical-work fallback within Quranpedia's classical-tafsir licence pathway. Its official Al-Fatiha 1:1 page explicitly says no separate tafsir exists for that ayah. It must not be represented as non-empty commentary for every ayah; exact dump coverage and the modern edition boundary still require validation.
- **Ma'alim al-Tanzil (al-Baghawi)**, Quranpedia book 2 (`tafsir-book-2.json.gz`, 4.3 MB compressed), is a new classical-work candidate: the official index lists all 114 surahs, the Al-Fatiha page includes interpretation beginning with the basmala, and Quranpedia describes the book as `متوسط`. However, the page identifies a modern Dar Taiba fourth edition with three editors; rights in their editorial contributions must be checked before bundling. Exact dump SHA-256 and 6,236-coordinate coverage are not yet verified.

No tafsir payload is approved for the installer yet. See `docs/content-reviews/default-tafsir-rights-and-coverage.md` (issue #61) for the exact evidence and gate.

All other tafsir editions are optional packs:
- Display only individually rights-approved books in the download catalogue.
- The user explicitly selects each edition to download; verify version and SHA-256 before atomic local import.
- Provide download progress, retry, offline availability, per-edition deletion, and storage estimates.
- Do not offer blocked, withdrawn, or rights-unclear books. A listing in Quranpedia is not itself an approval.
- Keep the default available in airplane mode even if optional downloads or updates fail.
- The full 147-book / 897.7 MB collection is not part of the installer.


### Default tafsir selection gate — updated 2026-12-02

Do not treat either candidate as a shipped or fully validated offline resource yet:
- Al-Muyassar (book 2012, 616 KB) is the preferred content experience and shows Al-Fatiha 1:1–1:7 commentary on the official page, but needs explicit permission from King Fahd Complex for in-app offline distribution.
- Jalalayn (book 272, 838 KB) fits the classical-work permission pathway but the official page explicitly has no independent commentary at Al-Fatiha 1:1; exact dump coverage has not been inspected.
- Ma'alim al-Tanzil / al-Baghawi (book 2, 4.3 MB) lists all 114 surahs and includes Fatiha/basmala commentary, but the exact Dar Taiba edition/editorial-rights scope and complete dump coverage remain to be verified.

The complete evidence and rightsholder boundary are recorded in `docs/content-reviews/default-tafsir-rights-and-coverage.md` (issue #61). No package is approved until exact payload hash, schema, source edition, coordinate coverage, and content review are verified.
