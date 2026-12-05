# Offline-First & Complete First-Release Acceptance Test Plan

**Applies to:** Athaar first public release  
**Decision:** Maximum offline-first; all agreed features must be complete before release.  
**Rule:** A test is PASS only when its evidence is recorded. “Implemented”, “CI queued”, and “build succeeded” are not equivalent to a verified user workflow.

## 1. Test environments

Run the suite across:
- Fresh install with network available.
- Fresh install in airplane mode / Wi-Fi and mobile data disabled.
- Existing install upgraded from every supported database schema version.
- App restart after data creation.
- Android physical device; Windows desktop; iOS physical device when that platform is part of the release.
- Arabic RTL and English LTR; light, dark, and system themes; minimum supported screen size and large text scaling.

Use deterministic fixtures and mocked network services for automated tests. Physical-device tests must use real operating-system services for audio, notifications, storage, permissions, and lifecycle.

## 2. First-launch offline acceptance — release blocker

| ID | Scenario | Expected result |
|---|---|---|
| OFF-001 | Install a clean build, enable airplane mode, launch | App reaches the usable home screen without DNS/HTTP dependency or indefinite loading |
| OFF-002 | First launch offline | All approved bundled Quran text, approved adhkar, UI fonts, source notices, and local defaults are available |
| OFF-003 | Open Quran, search, bookmark, note, settings, adhkar, memorization, impact, sharing | Core local screens work without network |
| OFF-004 | Force-stop and relaunch offline | Settings, last reading position, bookmarks, notes, counters, favorites, progress, and points persist |
| OFF-005 | Network unavailable during optional refresh | No startup failure; optional sync is deferred and retried safely |
| OFF-006 | Restore network after offline launch | Optional refresh runs in background; it does not duplicate content or overwrite local user data |
| OFF-007 | Clear app data and repeat OFF-001 | Deterministic local seed and migration behavior; no dependency on a previous online session |
| OFF-008 | Instrument HTTP client during first-launch offline flow | No mandatory remote call blocks `runApp` or core content availability |

**Hard gate:** OFF-001 through OFF-008 must pass before release.

## 3. Drift, migrations, and idempotency

- Verify every supported schema migration from the oldest supported version to the current version.
- Verify user settings, reading position, notes, bookmarks, adhkar counters/favorites, memorization sessions, points, and local notification settings survive migration.
- Run bundled seed import repeatedly; row counts and stable IDs must remain unchanged.
- Import bundled OpenDua entries, then simulate the full remote OpenDua catalogue refresh; assert no duplicate visible Arabic recitations using stable source-entry/variation/dua identity, not text-only matching.
- Ensure source refresh never resets user favorites, progress, custom entries, or completion history.
- Repeat the same qualifying memorization action on the same local day; points are awarded once while each practice session remains in history.
- Test transaction rollback and interrupted startup/import recovery.

## 4. Quran and Mushaf integrity

- Verify canonical Tanzil Uthmani v1.1 file hash, source manifest, notice, 114 surahs, canonical ayah totals, ordering, uniqueness, and non-empty text.
- Verify all 604 Hafs page mappings and ayah boundaries against the approved reference; retain machine-readable evidence.
- Test Arabic text is not normalized or rewritten in the canonical field; search normalization is separate.
- Verify RTL ordering for words, ayah markers, page navigation, and two-page layout.
- Verify basmala is a separate header where required and is not counted as an ayah; preserve Al-Fatihah and At-Tawbah exceptions.
- Verify surah-opening letters (including الم and other relevant muqatta'at) are rendered and counted according to the canonical source and approved Mushaf reference.
- Verify representative pages at the start/end of surahs, page boundaries, sajdah markers, and long/short lines.
- Perform physical-device screenshot comparison and human review; automated widget tests alone are insufficient.
- If the QCF font/page assets are not rights-cleared, test the approved official-source alternative and ensure no uncleared assets ship.

## 5. Content rights and offline availability

For every bundled or downloadable resource, validate the resource manifest fields: stable ID, title, author/translator/reciter, exact edition/version, source URL, retrieval date, SHA-256, license/permission, allowed offline uses, attribution, review status, and takedown contact.

- Tanzil: verify unchanged canonical text, notice, attribution, source link, and SHA-256.
- OpenDua: verify pinned v0.0.4 attribution, exact entry IDs, Arabic text, repetition counts, category mapping, and no invented grading/takhrij.
- Tafsir and translations: verify exact edition rights for local storage/download; do not treat live API approval as offline redistribution permission.
- Word meanings: verify word-coordinate alignment and licensed source; never generate missing meanings or mislabel English morphology as Arabic lexical meaning.
- Mushaf fonts/page data: verify every exact file and redistribution right, not just the package's code license.
- Audio: verify each reciter/provider conditions; user-requested private downloads only where permitted; no pre-bundled MP3 or rehosting.
- ASR: verify model, weights, tokenizer, runtime, and dataset rights independently.

For each approved offline content pack, install from scratch in airplane mode and verify it is present and usable. For user-download-only resources, verify the UI clearly states that download is required before offline use.

## 6. Adhkar and awrad

- Validate all required categories and the complete approved catalogue count against the pinned source manifest.
- Verify Arabic text, target repetition count, source reference, stable identity, and review status.
- Test counters at zero, target, over-target, reset/day rollover, favorites, custom adhkar, and progress persistence.
- Test repeated app launch and online catalogue refresh for duplicates.
- Test local reminders in airplane mode, after restart, permission denial, timezone change, and daylight-saving/time changes where applicable.
- Ensure no unverified entry is displayed as independently scholarly verified.

## 7. Audio and offline recitation

Automated tests:
- Accept valid audio content types; reject HTML/JSON/error payloads and truncated files.
- Validate Content-Length and checksum where available.
- For HTTP 206, parse Content-Range and require its start offset to equal the existing partial-file length; validate end/total coherence before appending.
- If Content-Range is missing or malformed, discard the partial or safely restart from byte zero; never append unverified bytes.
- Test 200 overwrite, valid 206 resume, malformed/missing 206 header, incorrect start offset, inconsistent total, 416 recovery, cancellation, timeout, low storage, and process interruption.
- Verify partial files are never presented as complete; retry and deletion are deterministic.
- Verify downloaded editions/surahs are discoverable after restart and playable without network.

Physical-device tests:
- Playback online, complete download, force-stop, enable airplane mode, relaunch, and play the downloaded surah.
- Test background playback, screen lock, notification controls, Bluetooth/headset, audio focus, calls/interruption, route changes, pause/resume, speed, repeat, ayah range, and lifecycle disposal.
- Test storage usage and delete-one/delete-all behavior.
- Verify provider and reciter attribution and ensure no audio is bundled/exported/shared/uploaded.

## 8. Tasmi / offline speech assessment

- Verify model and tokenizer checksums and exact licensed versions.
- Download or install the model, then disable all networks and verify inference still works.
- Test supported devices for memory, latency, thermal behavior, battery use, and crash recovery.
- Build a rights-cleared, speaker-diverse, human-labelled test corpus with qualified reviewers; keep training/evaluation rights separate from playback rights.
- Measure verse/word alignment, omission/repetition/substitution detection, false positives, false negatives, and uncertainty calibration.
- Test recitation with pauses, background noise, different microphones, dialect/accent variation, slow/fast pace, and similar-sounding words.
- If confidence is low, return “غير متأكد/بحاجة لمراجعة” rather than a false correction.
- Do not claim Tajweed, makharij, or religious correctness scoring unless separately validated and approved by qualified reviewers.
- Confirm temporary recordings are deleted after processing and are never uploaded without a separately approved consent flow.

## 9. Sharing, achievements, and points

- Render Arabic PNG share cards with valid PNG signature, expected dimensions, readable shaping, correct RTL, and safe long-text behavior.
- Verify optional translation/tafsir is included only when the selected resource permits the intended sharing/distribution.
- Verify share actions require an explicit user gesture and do not auto-publish.
- Verify achievement share content matches actual local activity.
- Verify points are idempotent and practice history is not discarded.
- Test sharing with no network; local rendering must work offline.

## 10. Notifications

- Local reminders are created, edited, disabled, and delivered offline.
- Verify permission denial and re-enabling, quiet hours, timezone changes, duplicate scheduling, reboot/restart, and notification tap routing.
- Admin announcements: verify push delivery only when network/service is available, local persistence after receipt, offline reading, expiry/version handling, and duplicate suppression.
- Verify the UI never claims a remote push can be delivered while the device is offline.

### Notification dispatcher and admin campaign QA — required

- **PUSH-001:** A scheduled campaign with `scheduledFor <= now` is selected; a future campaign is not selected.
- **PUSH-002:** Older-created future campaigns cannot starve campaigns whose scheduled time is already due.
- **PUSH-003:** Queued and due-scheduled campaigns are interleaved fairly, without exceeding the per-run maximum.
- **PUSH-004:** Empty queues and fewer available campaigns than the per-run maximum terminate normally; no worker loop may run indefinitely.
- **PUSH-005:** Two overlapping worker runs cannot both claim and send the same campaign.
- **PUSH-006:** A pre-send validation failure is marked failed without calling FCM.
- **PUSH-007:** An ambiguous FCM send outcome is marked `delivery_unknown` and is never automatically retried.
- **PUSH-008:** If FCM accepted the message but the Firestore completion update failed, the campaign is marked `delivery_unknown` with `acceptedByFcm=1` when the follow-up state write succeeds.
- **PUSH-009:** The admin console visibly labels `delivery_unknown`, shows the manual-review note, and includes it in the completed/ended filter.
- **PUSH-010:** A completed campaign means FCM accepted the topic message; the UI must not claim confirmed delivery or reading on each device.

**Release gate:** PUSH-001–PUSH-010 must pass before enabling production broadcasts. Any `delivery_unknown` campaign requires operator reconciliation before manual resend.

## 11. Accessibility, privacy, backup, and security

- WCAG AA contrast in light/dark themes; Arabic RTL and English LTR; 1.0x–2.0x text scaling; no overflow or clipped Quran text.
- TalkBack and VoiceOver semantics, focus order, labels, and actionable controls on physical devices.
- Verify local backup/export and restore preserve user-owned data and schema version; corrupted/partial backups fail safely.
- Verify deletion/reset behavior and ensure user notes/recordings are not sent to external services.
- Inspect network requests and permission prompts against the published privacy policy.
- Verify no secrets, personal recordings, or unlicensed content appear in repository, logs, backups, or CI artifacts.

## 12. Build, upgrade, and release gates

- Exact-head CI: format, code generation, static analysis, unit/widget/integration tests, Android, Windows, Web (if shipped), and iOS jobs as applicable.
- Production Android signing: signed AAB/APK from protected production workflow; debug-signed APK is test-only.
- iOS: signed archive/IPA and TestFlight/device installation if iOS is in the release target.
- Windows: installer/portable package and Authenticode signing if required by distribution.
- Verify app version consistency, artifact naming, SHA-256 checksum files, dependency/source notices, and reproducible release metadata.
- Fresh-install and upgrade tests on each supported platform; no data loss and no first-launch network requirement.
- Record artifact hash, commit SHA, workflow run, signing identity, test evidence, known limitations, and owner approval.

## 13. Evidence and sign-off record

For each test, record:
- Test ID and exact app commit/build.
- Platform/device/OS and network state.
- Steps and expected result.
- Actual result: PASS / FAIL / BLOCKED / NOT RUN.
- Logs, screenshots, hashes, and relevant CI run URL.
- Tester and date.

**Release gate:** no first public release while any required test is FAIL, BLOCKED, or NOT RUN. A project owner must review the evidence and explicitly authorize release.


### Tafsir offline packaging tests — required

- **TAF-001:** Fresh install in airplane mode; the single approved compact default tafsir is available offline. Coverage is checked against all canonical Hafs ayah coordinates; each ayah must resolve to a non-empty explanation, a valid range-level explanation, or an explicit source-documented “no separate explanation” state. No missing content may be fabricated. A candidate with undocumented gaps fails.
- **TAF-002:** Verify bundled tafsir manifest version, SHA-256, source ID, author, edition and license record.
- **TAF-003:** Audit expected coverage against canonical Quran coordinates; detect missing, duplicate, out-of-range and empty records. Do not count an empty record as a successful explanation.
- **TAF-004:** Open representative entries from the beginning, middle and end of the Quran in airplane mode; verify Arabic shaping, RTL, source label and association with the correct ayah.
- **TAF-005:** Download an individually approved optional tafsir pack; verify checksum, version, atomic import, offline display after restart and accurate storage accounting.
- **TAF-006:** Interrupt and resume an optional pack download; no partial pack may appear selectable before verification/import completes.
- **TAF-007:** Delete one optional tafsir edition; only that edition's payload is removed, while the default tafsir, notes, bookmarks and reading progress remain.
- **TAF-008:** A blocked, withdrawn, or rights-unclear edition has no usable download action.
- **TAF-009:** With no network, optional catalogue refresh/update failure must not affect the default tafsir or Quran reader.
- **TAF-010:** After reconnecting, apply an approved content update idempotently; do not overwrite user data or retain withdrawn content.

**Release gate:** the compact default must pass TAF-001–TAF-004; optional download management must pass TAF-005–TAF-010 before it is offered publicly.


- **TAF-011:** Verify the exact default edition's distribution permission covers embedding inside the Android/Windows/iOS app package and local offline use. Catalogue presence or API access is not sufficient.
- **TAF-012:** Check the exact edition's publisher/editor/edition metadata. Ensure a modern publisher's rights are not incorrectly treated as cleared by the underlying classical text's public-domain/shared-heritage status.
- **TAF-013:** Explicitly detect known missing entries (for example, Jalalayn Al-Fatiha 1:1); the UI must not display a different tafsir under the selected book's name or invent a replacement.
