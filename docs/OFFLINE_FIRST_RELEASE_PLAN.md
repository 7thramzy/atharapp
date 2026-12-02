# Offline-first complete first-release execution plan

**Decision approved by product owner:** 2026-12-02  
**Release scope:** complete all agreed first-release features before the first public release.  
**Architecture:** maximum offline-first; all content that Athaar is explicitly licensed to redistribute in the app package must be available locally on the first launch.

This plan supersedes any MVP-first or download-after-first-online-launch assumption. It does not override source-specific licences, privacy requirements, or religious-content review.

## 1. Non-negotiable acceptance principles

1. A fresh install must expose the complete approved offline baseline without requiring account creation, network access, or a first-online-launch import.
2. Seed approved immutable reference content from versioned, hash-verified assets or a deterministic local database bootstrap. User data remains in Drift and must never be overwritten by content refreshes.
3. Every content asset must have a resource-level approval record covering the exact edition/file, hash, attribution, offline bundling, storage, commercial scope, and withdrawal conditions.
4. If a licence permits private user-initiated downloads but not installer bundling, do not bundle it. Either obtain explicit bundling permission or select a genuinely cleared alternative. The first-release gate remains blocked until the promised offline experience is met.
5. Online services are optional enhancements. Network failure must never disable already installed Quran reading, approved reference content, user records, local reminders, or previously downloaded audio.
6. Never claim tasmee, Tajweed assessment, scholarly verification, or a completed offline corpus unless the corresponding implementation and evidence exist.
7. No PR is merged and no production release is issued without owner approval and all required checks.

## 2. First-launch offline baseline

### Must be present and usable immediately
- Canonical Tanzil Uthmani v1.1 Quran text, verbatim, with required notice, attribution and source link.
- Verified Hafs reading data and the complete page/surah/ayah mapping required by the selected renderer. QCF embedded assets remain blocked until exact asset rights are cleared or replaced by official rights-cleared assets.
- Approved adhkar catalogue and Arabic recitation text, with source metadata and clear review state. OpenDua v0.0.4 may be seeded only with its required CC BY 4.0 attribution and underlying-text rights checks; entries remain explicitly unreviewed until qualified review is complete.
- Local search index, bookmarks, notes, last-read position, reading/revision plans, counters, preferences, and points ledger.
- Local reminder definitions and schedules. OS-delivered local notifications must work without a server.
- App help, accessibility labels, source/licence notices, and privacy disclosures required for offline use.

### Must be available offline after first launch, without a network dependency
- Selected, rights-cleared translations, tafsir editions and word-level explanatory data, seeded in the install package or first-party local database.
- Recitation audio for the supported launch reciter(s), if and only if exact recording rights permit installer bundling. Otherwise obtain explicit permission or replace the source; private download rights alone are insufficient.
- Any on-device speech model and token files required by an approved tasmee feature, with exact model/data rights, verified hashes and a reproducible offline inference path.

### Online-only capabilities (clearly labelled; must fail gracefully)
- Admin push-notification delivery and remote registration.
- Content catalogue refreshes, app updates, optional cloud backup/sync, and user-requested downloads not included in the install package.
- Remote tafsir/translation/audio providers where the exact resource licence does not permit local redistribution. These cannot be presented as satisfying the approved full-offline release promise.

## 3. Workstreams and release gates

### A. Rights and content supply
- Build a signed-off content inventory for Quran text, Mushaf fonts/layout, translations, tafsir, Arabic/English word glosses, adhkar, audio, ASR models and fonts.
- For every item record exact source, edition/version, file hash, licence/permission, allowed bundle/offline/cache uses, required attribution, withdrawal path and reviewer.
- Resolve QCF asset provenance; use official KFGQPC assets or another approved renderer if necessary.
- Secure offline redistribution rights for at least the launch tafsir, translation and audio selections. If not possible, replace with suitable licensed editions; never silently fall back to online-only content.
- Complete qualified scholarly review of adhkar and religious explanatory content. Keep unreviewed status visible until signed off.
- Release gate: zero BLOCKED or RESEARCH REQUIRED assets in the shipped offline baseline.

### B. Deterministic first-run provisioning
- Add a versioned content manifest containing schema/version, source IDs, licences, SHA-256, expected item counts and attribution records.
- Seed content during build/bootstrap, not by fetching a remote catalogue on first launch.
- Verify hashes and expected counts before exposing the library. Corrupt/missing content produces a clear recoverable error, not partial or fabricated text.
- Make provisioning idempotent across app restarts and upgrades. It must preserve bookmarks, notes, reading position, counters, favourites, memorization history and points.
- Provide explicit content-pack versioning and a safe migration/rollback strategy.
- Release gate: airplane-mode fresh install reaches a fully populated home/library with all approved baseline content.

### C. Quran and Mushaf correctness
- Preserve canonical Tanzil text byte-for-byte; keep search normalization separate.
- Verify 114 surahs, 6,236 ayahs, order, unique coordinates, non-empty text and source hash.
- Validate 604-page Hafs mapping, page boundaries, surah starts, basmala treatment, Al-Fatihah/At-Tawbah exceptions, and isolated opening letters such as الم.
- Verify RTL order, glyph shaping, waqf signs, verse markers, line wrapping, font scaling and navigation on physical devices.
- Release gate: automated integrity suite plus documented visual review sample and full boundary-map checks; no visual claim based on widget tests alone.

### D. Adhkar, reminders and notifications
- Bundle the approved adhkar text locally; keep source, category, repetition count, review state and stable source IDs.
- Prevent duplicate imports across app upgrades and remote catalogue refreshes; map stable source IDs and preserve user state.
- Local reminders must work offline and respect permission denial, timezone changes, reboot and daylight-saving/time changes where applicable.
- Admin push is explicitly online-only and must be permission-gated, role-authorized and safe when the device is offline.
- Release gate: first-launch offline library, no duplicate entries, local reminder tests and admin authorization tests.

### E. Audio and memorization
- Include a launch audio pack only after recording-level installer-bundling permission is documented. Otherwise secure written permission or select another cleared source.
- Verify downloaded-file integrity, resume semantics (including Content-Range), storage quotas, cancellation, retry, deletion and database/file consistency.
- Test foreground/background playback, lock screen, Bluetooth, audio focus, interruptions, force-stop and offline restart on physical devices.
- Tasmee is a separate release feature: require licensed model and evaluation data, reproducible offline inference, speaker-disjoint benchmark, omission/repetition/substitution test sets, confidence/uncertain outcomes, privacy-safe recording lifecycle and qualified human evaluation. ASR text similarity must not be represented as Tajweed or religious correctness.
- Release gate: all advertised audio/tasmee functions pass device and human-review gates; otherwise do not advertise them as shipped.

### F. Study, reflection and sharing
- Bundle only approved local translation/tafsir/gloss resources with attribution and immutable source text.
- Word meanings must align to the exact surah/ayah/word coordinate; hide a gloss if alignment is uncertain. Do not invent Arabic glosses.
- Share-ayah images must render Arabic RTL correctly, support optional approved translation/tafsir, include source/edition attribution and pass Arabic typography snapshots.
- Achievement sharing must disclose only user-selected activity data; points must be idempotent and derived from local ledger events.
- Release gate: offline content rendering, image golden/snapshot tests, long-text layout and privacy review.

### G. Platform, accessibility, privacy and release
- Complete Android, Windows and iOS builds; signed production artifacts require owner-managed credentials and must never expose secrets in repository or logs.
- Test screen readers, semantic labels, contrast, dynamic text, RTL, keyboard navigation (Windows), reduced motion and light/dark themes.
- Publish a legally reviewed privacy policy matching actual data flows, permissions, push registration, microphone use, local storage, backup and deletion.
- Test install, upgrade, migration, rollback/recovery, low-storage, denied permissions, offline/online transitions, network timeout and app restart.
- Release gate: production signing, store metadata, support contact, rights register, privacy review, device QA and owner approval.

## 4. Required test strategy

### CI on every PR
- dart format --set-exit-if-changed, flutter analyze, all unit/widget/integration tests.
- Drift schema generation and migration tests from every supported previous schema.
- Content manifest validation: schema, unique IDs, exact expected counts, SHA-256, licence/attribution presence, no blocked asset in production bundle.
- Quran integrity: canonical source hash, 114/6236 counts, coordinate uniqueness/order, page mapping and exception fixtures.
- Provisioning idempotency and preservation tests for every user-owned table.
- Offline contract tests with all network clients forced to fail; app startup and baseline repositories must still succeed.
- Adhkar deduplication, stable-ID migration and user-state preservation tests.
- Audio download/resume integrity and malformed/missing Content-Range tests.
- Points idempotency, share-card RTL/golden tests, notification role/permission tests.
- Android/Windows/iOS compile/build checks where supported; dependency and secret scanning.

### Device acceptance matrix before release
- Fresh install in airplane mode on Android, Windows and iOS (where supported).
- First launch, close/reopen, force-stop/reboot, upgrade from previous release and database migration.
- Quran reading/search/navigation and representative 604-page visual checks.
- Adhkar browsing/counters/local reminders.
- Translation/tafsir/gloss lookup from local content packs.
- Audio play, background, interruption, download, delete and offline restart.
- Accessibility, RTL, dynamic text and low-storage behavior.
- Push notification behavior online and safe offline degradation.
- Backup/export/delete and privacy data-flow verification.
- Record device/OS/build, test steps, expected/actual result, evidence and tester sign-off. CI is not a substitute for physical-device QA.

## 5. Execution order

1. Freeze the product scope and content-rights inventory.
2. Close all licensing blockers for the promised offline content baseline.
3. Implement deterministic bundled content packs and first-launch bootstrap.
4. Close Quran/Hafs integrity and visual QA.
5. Complete adhkar, local reminders, audio and approved tasmee work.
6. Complete study/word meanings, sharing, points and accessibility.
7. Complete privacy, backup/export/delete, platform builds and production signing.
8. Run full CI and physical-device acceptance matrix.
9. Conduct final rights, privacy, religious-content and owner review.
10. Only then prepare and approve the first public release.

## 6. Current known blockers carried forward

- QCF package-embedded font/page-data asset rights require exact provenance or replacement.
- No offline-bundle approval currently exists for a specific Arabic tafsir corpus or Arabic word-meaning edition.
- AlQuran Cloud recitation terms currently support private personal/educational downloads, not installer-bundled or re-hosted audio.
- OpenDua content requires correct attribution and qualified review; entries must not be labelled scholarly-verified prematurely.
- Automated tasmee is not approved as a production feature until rights, benchmark, offline inference and human evaluation gates pass.
- Public privacy policy and production signing remain incomplete.
- Physical-device QA remains mandatory.

**Definition of done:** every first-release feature is implemented, every shipped content asset is rights-cleared for its exact distribution mode, the approved baseline works on a clean install without internet, all CI and device acceptance checks pass, and the owner explicitly approves release.
