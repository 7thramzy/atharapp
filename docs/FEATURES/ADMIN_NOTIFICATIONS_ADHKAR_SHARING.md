# Feature plan: Admin notifications, Adhkar, and sharing

Tracking issue: https://github.com/7thramzy/atharapp/issues/38

## Product scope

### Admin announcements — offline-only delivery
- No ordinary-user account, per-device Firestore token record, or recipient list. Optional FCM topic broadcasts and an admin-only campaign store are part of the release.
- Administrators publish reviewed announcements as versioned app content in `assets/content/announcements/announcements-v1.json`.
- The app displays bundled announcements locally after the user installs the corresponding app/content update.
- User-created reminders remain local OS notifications, with permission requested only in context.

### Offline adhkar and daily wird
- Categories: morning, evening, after salah, sleep/waking, home, mosque, food, wudu, travel, distress, and Quranic/Prophetic supplications.
- Each record carries Arabic text, repetition count, occasion, source citation, hadith grading when verifiably available, and source/license metadata.
- Bundle reviewed core data for offline use; optional data updates must be versioned and integrity-checked.
- Search, favorites, progress, and per-category completion.
- Never infer a hadith grading or attribution. Preserve variant morning/evening wording as separate reviewed forms.
- Dataset selection must be license-first. Retain required notices and review text against primary hadith references. Do not bundle third-party translations, audio, or editorial arrangement without separate rights clearance.

### Dataset integration — OpenDua v0.0.4 (candidate only; not bundled)
- Candidate source: https://opendua.org/v0.0.4/catalogue.json; published catalogue contains 267 entries across 132 chapters and includes Arabic, editorial translation/transliteration, source references, ordered recitation steps, and audio metadata.
- OpenDua's independently authored English, transliteration, editorial metadata, and dataset structure are published under CC BY 4.0. Its licence explicitly does not claim ownership of the underlying Quranic, hadith, or supplication text.
- Required attribution to preserve with the dataset: "OpenDua dataset v0.0.4 (https://opendua.org), by Ihsan Labs at the Human Development Fund. Based on Hisn al-Muslim by Sa'id ibn Ali ibn Wahf al-Qahtani. OpenDua editorial text, dataset structure and the recitation by Muhammad Jumah are licensed CC BY 4.0. OpenDua makes no ownership claim over the underlying religious texts."
- The former first-online-launch download was removed for the offline-only release. The currently bundled seed contains only Ayat al-Kursi and the three Quls for morning/evening; it is explicitly not a complete Sunnah adhkar collection. OpenDua remains a candidate only: acquire and fingerprint the exact catalogue, extend the local schema to preserve variations and ordered blocks, complete qualified Arabic/source review, and approve redistribution before bundling it.
- Audio is separately licensed CC BY 4.0 with reciter credit, but audio inclusion is a separate decision and is not required for the initial offline text library.
- Sources: https://opendua.hdfund.org/downloads/ ; https://opendua.hdfund.org/licence/data/ ; https://opendua.hdfund.org/methodology/ .

### Share an ayah
- Select one ayah or a range from the reader and render a high-resolution image card.
- Elegant Islamic visual templates; correct RTL, shaping, diacritics, waqf signs, and licensed Quran fonts.
- Modes: ayah only; ayah plus a user-selected licensed translation; ayah plus a short licensed tafsir excerpt with attribution.
- Preview before save/share; support common portrait and square aspect ratios.
- Never clip or silently omit any part of the selected ayah/range. Long selections must flow to additional cards or a readable multi-card layout.

### Share reading/recitation progress
- Separate templates for reading and recitation achievements.
- Show only selected metrics: reading amount, completed wird, recitation sessions, progress, and points.
- Points must be computed from trusted, auditable events with idempotency and anti-duplication controls.
- Do not award points merely for opening a screen or replaying a network request.
- Recording a recitation is not proof of correctness; no automated correctness score unless a separately validated and approved assessment system exists.
- Sharing is always user-initiated. Hide personal identifiers by default and allow each metric to be toggled off.

## Implementation sequence
1. Inspect current architecture and identify notification/backend readiness, existing adhkar models/screens, progress event sources, and image export dependencies.
2. Keep the OpenDua v0.0.4 integration version-pinned; add a verified SHA-256, review Arabic and references against primary sources, and preserve the CC BY 4.0 attribution.
3. Complete local-first adhkar search/favorites/progress, and verify the first online import plus subsequent offline use on physical devices.
4. Implement share-card rendering and export for ayah/translation/tafsir and achievement variants.
5. Implement secure admin-only campaign management and opt-in FCM topic subscription; never create anonymous end-user identities.
6. Add points ledger and event deduplication; keep scoring rules transparent and versioned.
7. Run unit, integration, RTL/visual regression, offline, permission, and device tests.

## Acceptance gates
- All core adhkar work offline and each entry has verifiable source metadata.
- License/attribution notices ship with all bundled datasets.
- No admin send capability can be invoked by an ordinary client.
- Scheduling respects local timezone, user preferences, and OS permissions.
- Image cards pass Arabic shaping/RTL/diacritics tests on long and short ayat and do not clip text.
- Points are reproducible from the event ledger and duplicate submissions cannot inflate totals.
- No user progress is shared without an explicit share action and preview.
