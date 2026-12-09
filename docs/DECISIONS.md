# Athaar architecture decision records

Decisions are intentionally small and explicit. Amend an existing decision only through a reviewed PR that states the reason and migration impact.

## D-001 — Independent product, not a full fork

**Status: ACCEPTED**

Athaar has its own repository, name, navigation, design system, and product model. Reuse selected MIT-licensed code only after file-level review. Do not copy an entire upstream app to save setup time.

## D-002 — Flutter mobile application

**Status: ACCEPTED**

Flutter targets Android and iOS. Codespaces removes the need for a local Flutter setup; cloud CI and build tools provide compilation. Physical-device QA is still required.

## D-003 — Drift is the only local database

**Status: ACCEPTED**

Use Drift + SQLite for Quran reference data and user-owned local progress. Do not use Hive, Isar, ObjectBox, or SharedPreferences as competing domain persistence layers.

## D-004 — Backend integration is the last infrastructure phase

**Status: ACCEPTED**

Supabase remains a candidate, not a current dependency. Do not create a Supabase project, add SDKs, configure Auth, or create cloud schema before the local MVP and sync contract are validated. Laravel is not part of the current plan.

## D-005 — Riverpod is the single state/dependency layer

**Status: ACCEPTED**

Use Riverpod 3 for application state and dependency composition. Do not add GetIt as a second global service locator. GoRouter handles navigation.

## D-006 — Arabic first, English second

**Status: ACCEPTED**

Default locale is Arabic with RTL. English is the next supported UI locale. Use Cairo for interface typography only after including the SIL OFL notice. Quran text uses a separate reviewed Uthmani script font and must not be altered.

## D-007 — Athaar visual identity

**Status: ACCEPTED**

- Primary petrol/emerald: #006F88.
- Silver support: #C9CDD2.
- Restrained gold for milestones and selected status.
- Warm cream light theme.
- Dark slate dark theme.
- Avoid excessive glassmorphism or animation in Quran reading; accessibility and text legibility take priority.

## D-008 — Tanzil Uthmani is the initial offline Quran text source

**Status: ACCEPTED, subject to manifest verification**

Use Tanzil Quran Text Uthmani v1.1 as the first bundled Arabic Quran candidate. Keep it verbatim, preserve its provided notice, attribute Tanzil Project, and link to tanzil.net. Any search normalization lives in a separate field. Record the exact downloaded options, version, hash, and retrieval date before importing it.

Do not bundle Quran Foundation API content as a static dataset. QF terms impose separate storage/sync and redistribution limits.

## D-009 — Every tafsir, translation, font, and recording has its own rights record

**Status: ACCEPTED**

QUL is a resource catalogue, not a blanket data license. Do not bundle a resource until its exact record, edition, rights holder, license, attribution, offline and commercial use conditions are known. KFGQPC and Cairo are preferred font sources under their published digital-use/OFL conditions, subject to the exact asset record.

## D-010 — No prepackaged recitation audio in the MVP

**Status: ACCEPTED**

Use no bundled MP3 files in the initial app. AlQuran Cloud/Islamic Network may be considered for user-initiated streaming under its terms and reciter-level review. EveryAyah remains blocked until clear recording rights are documented. No rehosting, remixing, or model training on playback assets.

## D-011 — Multiple coding agents use isolated branches and path ownership

**Status: ACCEPTED**

Agents may work concurrently only on disjoint path sets, one issue per agent, with a recorded claim, unique branch, PR, tests, and handoff. The coordinator owns shared files, the work board, and project status. No agent pushes directly to main. See docs/AGENT_WORKFLOW.md.

## D-012 — Personal impact is private and non-competitive

**Status: ACCEPTED**

Reading, memorization, and adhkar activity is private by default. No public worship rankings, shame-based reminders, or automatic sharing. Family and group visibility is explicit opt-in.

## D-013 — AI assistance is not religious authority

**Status: ACCEPTED**

AI reflections cite approved sources and are distinguished from reviewed material. Recitation assessment exposes uncertainty and routes uncertain cases to a qualified teacher. AI-generated material must not invent verses, hadith, tafsir, or rulings.

## D-014 — Donations are out of MVP

**Status: ACCEPTED**

No real financial transaction before legal operating status, payment-provider eligibility, case verification, double-entry immutable ledger, idempotent webhooks, reconciliation, separated approval/disbursement, refund handling, audit, and public reporting are designed and tested.

## D-015 — QCF Hafs Mushaf renderer

**Status: ACCEPTED — TECHNICAL INTEGRATION COMPLETE ON PR #16; RELEASE QA OPEN**

**Context:** Athaar needs a page-based Hafs renderer with 604-page Mushaf layout, optional two-page layout, Tajweed coloring, verse/word highlighting, and word interaction. `qcf_quran_plus` is the first candidate for a controlled technical evaluation.

**Decision:**

- Use `qcf_quran_plus` 0.1.1 as Athaar's Hafs (604-page) renderer behind an Athaar-owned adapter. Pin the package version while relying on its internal page repository; the internal import stays inside `QcfQuranPlusHafsRendererAdapter`.
- Keep an Athaar-owned renderer adapter boundary and a stable Quran-position contract. Package types and callbacks must not leak into feature/domain interfaces.
- Riverpod remains the only application state/dependency layer. Drift remains the only persistence layer for user-owned/domain records. Material 3 and Athaar design tokens remain authoritative.
- Tanzil Uthmani v1.1 remains Athaar's immutable canonical Arabic reference. QCF page data, fonts, page glyphs, and metadata may only be used as rendering assets after independent provenance and rights review; they must not replace or silently mutate the Tanzil reference.
- Do not import the package's own state-management, persistence, or screen architecture into Athaar.
- Do not add `quran_library` or `mushaf` to this integration. Do not call `QcfFontLoader.setupFontsAtStartup`; it iterates all 604 page fonts. Initialize QCF page metadata once and load only the current page and next page through the adapter.

**Required gates before public distribution/store release:**

1. Flutter 3.50.0 / repository Dart toolchain: dependency resolution, static analysis, API smoke tests, and Android/iOS/Windows compile checks.
2. Asset footprint and startup: the package contains 604 compressed Tajweed page fonts totalling 68,711,812 bytes and three other TTF files totalling 1,898,988 bytes (70,610,800 bytes / 67.34 MiB combined). CI built an Android debug APK measuring 251,830,435 bytes (240.16 MiB). This is a large APK and release-size optimization/measurement must be completed before a store release. First-open latency, memory, disk-cache growth, and visible-page loading still require physical-device measurement.
3. Content and font rights: identify the rights holder and exact source/version for every TTF and page-data asset. The package's MIT code license is not a license for third-party fonts or Quran/page-layout data. No redistribution approval is inferred from package availability.
4. Quran integrity: adapter tests verify page 1 (Al-Fatiha 1:1), page 2 (Al-Baqarah 2:1), and ayah-to-page mappings for those anchors. Upstream parser inspection confirms the word index starts at zero and the same index is used by `WordHighlight` and `onWordTap`. Full 604-page boundary verification against the canonical Tanzil dataset and on-device tap testing remain open.
5. Rendering QA: verify page count, page order, Arabic shaping, RTL, Material 3 composition, light/dark theme, font scaling, single/two-page layout, and small-screen behavior on supported devices.

**Exit rule:** The technical integration is accepted on PR #16 after CI passed Flutter 3.50 analysis/tests and Android/iOS/Windows builds. Do not publish a store/release binary until full page-map integrity, physical-device rendering, startup/cache behavior, and the large APK size have been reviewed. The dependency is pinned to 0.1.1 and can be replaced without changing Athaar's adapter/domain contract.

**Tracking:** GitHub issue #15 and `docs/experiments/qcf-quran-plus-spike.md`.

## D-016 — User-requested offline recitation downloads

**Status: ACCEPTED WITH PROVIDER TERMS AND PRIVATE-STORAGE RESTRICTIONS**

- AlQuran Cloud / Islamic Network terms last reviewed 2026-11-27 and last updated by the provider 2026-11-13.
- Permit user-requested streaming, embedding and downloads for personal and educational use. Recordings remain copyrighted by the reciter/rightsholder, and a reciter may request removal from a commercial product.
- Athaar may stream a selected ayah online and download one complete surah file for offline personal/educational listening, using the documented CDN endpoint.
- Store files only in app-private device storage. Do not export, share, upload, mirror, re-host, bundle in the installer, or use recordings for model training/evaluation.
- Provide per-surah and per-reciter deletion controls; surface failed downloads; remove/disable withdrawn recordings.
- Re-review the provider terms before any advertising, paid feature, subscription, commercial distribution, or use beyond personal/educational listening.
- Web preview does not provide offline audio downloads; native Android, iOS and Windows are the target offline storage platforms. Windows playback requires a registered just_audio Windows implementation.
- Full offline downloads can consume substantial storage. The user must explicitly initiate downloads and confirm full-Quran download.


## D-017 — Maximum offline-first first launch

**Status: ACCEPTED — 2026-12-02**

- Athaar's core experience must be usable from a fresh install without network access.
- Every exact content resource whose license/permission allows redistribution inside the application must be bundled or deterministically seeded locally before first use.
- The app must not block startup or core content access on an online catalogue, remote API, account, or synchronization call.
- User-requested private-download resources remain user-download-only; they must not be pre-bundled, re-hosted, exported, or cached beyond their terms.
- Online-only services (including remote admin push delivery and any future cloud synchronization) must be clearly identified as network-dependent. Received content may be cached locally within its terms for offline viewing.
- The content-source register remains authoritative. This decision never overrides an exact resource license, provider restriction, or rights-holder permission.
- Drift remains the local source of truth; remote synchronization, if approved later, is an optional layer and must preserve local user data.

## D-018 — Complete agreed feature set before first public release

**Status: ACCEPTED — 2026-12-02**

- The first public release is not an MVP limited to the current screens. All agreed first-release features in `docs/qa/offline-complete-first-release-plan.md` must be implemented and accepted before release.
- Required areas include Quran/Mushaf integrity and RTL, rights-cleared offline tafsir/translations/word meanings, complete adhkar, audio/offline playback, validated offline Tasmi, memorization/progress, achievements/points, share cards, local reminders/admin announcements, accessibility, backup/restore, privacy, and signed supported-platform builds.
- Features that cannot pass rights, safety, privacy, or technical validation remain blocked and must use an approved alternative; they must not be represented as complete.
- Donations remain excluded under D-014 until all legal and financial gates pass. Public communities/family features require a separate safeguarding, moderation, authentication, and privacy decision.
- Release requires passing the acceptance matrix, physical-device QA where applicable, exact-head CI, production signing, and explicit project-owner authorization.

## D-019 — Local-only user data and simultaneous Android/iOS launch

**Status: ACCEPTED — 2026-12-04; supersedes any earlier proposal for accounts or cloud sync in the first release**

- The first public release targets Android and iOS together. Neither platform is a follow-on release.
- Athaar does not provide user accounts, anonymous Firebase identities, sign-in, cloud profiles, remote user-data storage, or cross-device synchronization for ordinary users in the first release. Separately provisioned administrators may sign in to the protected campaign console.
- Drift + SQLite is the sole source of truth for user-owned data: bookmarks, notes, reading position, adhkar counters, memorization progress, settings, local reminders, and achievements.
- User data remains on the device. Backup/export and restore are user-initiated local file operations; no automatic cloud backup is permitted.
- Core reading, adhkar, saved progress, reminders, and sharing must work after a fresh install with the device offline. No network request may block startup or a core local workflow.
- Optional online reference downloads may remain only when explicitly requested by the user, with a clear source disclosure, local caching, and a fully usable offline state after download. No background collection or upload of user activity is allowed.
- Remote push is permitted only as an optional, separate broadcast transport: opted-in installations subscribe to one FCM topic without Firebase Auth identities, anonymous accounts, Firestore user profiles, or server-side recipient lists. Admin campaigns are stored separately and sent to that topic. FCM technical tokens/topic membership are not Athaar user accounts or personal-data sync. Local reminders continue to use OS notification scheduling.
- The app must not silently fall back to a cloud account, sync queue, analytics identifier, or remote backup. Tests must assert that core workflows make no network calls.
- Android and iOS each require exact-head CI builds, signing readiness, clean-install/upgrade checks, and physical-device acceptance before either store submission. A successful simulator build is not a substitute for device QA.

**Compatibility note:** Existing installations may contain legacy notification preferences or cached remote content. Migration must preserve local Drift data, disable remote registrations without requiring sign-in, and avoid deleting user-owned records.


## D-020 — Replace QCF glyph renderer with licensed Tanzil text renderer

**Status: ACCEPTED**

The QCF package's embedded font/page assets lacked verified file-level redistribution provenance. Remove the package and its page-specific assets rather than attempt to relicense them. Keep Tanzil Uthmani v1.1 as the immutable canonical Quran text and render it as reflowable RTL text using Amiri Quran Regular 1.003 (SIL OFL 1.1).

The bundled Tanzil ayah records carry the source metadata fingerprint and a page number for every ayah. Use those page numbers for logical navigation across 604 groups, while explicitly not claiming the line layout or visual composition of the Madinah Mushaf. Keep verse/word interaction, Drift bookmarks and reading position, study/lexicon navigation, and audio/tasmi position synchronization behind Athaar-owned interfaces.

The QCF package remains recorded as blocked and excluded. Android+iOS, offline-first operation without accounts, and FCM/admin notifications remain product invariants.
