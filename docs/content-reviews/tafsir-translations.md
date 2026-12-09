# Tafsir and translation source review

**Review date:** 2026-12-06  
**GitHub issue:** #3  
**Scope:** Exact translation and tafsir editions for in-app display, online retrieval, offline storage, redistribution, commercial use and attribution. No tafsir or translation text is copied into this dossier.

## 1. Decision summary

| Resource | Current decision | Allowed use / limits |
|---|---|---|
| QuranEnc translations catalogue and per-ayah API | **APPROVED FOR LIVE END-USER DISPLAY, subject to its publication terms and exact edition metadata.** | Continue fetching one selected translation/ayah at a time, show QuranEnc and the exact edition metadata, and preserve the published translation and footnotes verbatim. |
| QuranEnc downloaded/offline translation files | **IMPLEMENTED AS AN EXPLICIT USER-DOWNLOAD FEATURE; each exact edition remains subject to its publisher conditions.** | No translation is bundled or downloaded on selection/open. The user explicitly installs a selected edition's 114 surah responses, with progress, cancellation, retry and local reuse. Preserve attribution/version and obtain written clarification before monetized distribution. |
| QuranEnc Arabic tafsir | **NOT APPROVED by the translation terms alone.** | The public API documentation describes translations, not a general tafsir endpoint or a licence for an arbitrary tafsir text. Review each exact tafsir edition and rights holder separately; link externally until cleared. |
| Al-Jami' Al-Wajiz fi Tafsir Ay al-Kitab al-Aziz — Sheikh Dr. Ayman Fathih Al-Amer | **APPROVED FOR VERBATIM REDISTRIBUTION, INCLUDING OFFLINE COPIES, UNDER CC BY-ND 4.0. Athaar installs the pack only after an explicit user action.** | Author's own repository gives an explicit licence allowing redistribution in any medium and for any purpose, including commercial, subject to attribution and no derivatives. Preserve the text unchanged and credit the author with the licence link. |
| QUL Tafsir Muyassar Arabic (resource 38) | **BLOCKED** | Its resource-specific licence page states that copyright information is not available. |
| QUL Tafseer Al-Saadi Arabic (resource 24) | **BLOCKED** | The prior resource-level review found no copyright information on its licence page. QUL's general commercial-use FAQ does not override that missing resource-specific rights evidence. |
| QUL Arabic Al-Mukhtasar (resource 251) | **BLOCKED** | Its resource-specific licence page states that copyright information is not available. |
| Quran Foundation (QF) Tafsir resources | **FUTURE CANDIDATE — only through QF's terms and Content Sync where available.** | App display is allowed under the Developer Terms. No separate data bundle, raw-content redistribution or offline copy from regular API responses; use Content Sync for any resource available there and sync at least every seven days when online. |

## 2. QuranEnc translations — exact API, conditions and implementation

Official publisher/API pages:
- API and translation catalogue: https://quranenc.com/en/home/api/terms
- Terms of use for translation content: https://quranenc.com/en/home/about/terms-of-use
- API OpenAPI description: https://quranenc.com/openapi.json

The API catalogue returns per-edition data such as translation key, direction, language ISO code, version, last-update timestamp, title, description and download links where available. The per-surah and per-ayah endpoints return the selected translation together with footnotes and the requested surah/ayah coordinates.

The publisher's current published terms state that translation contents may be downloaded and republished if all of the following conditions are observed:

1. Do not modify, add to, or delete any of the translation content.
2. Clearly identify the publisher and source as QuranEnc.com.
3. Mention the version number when republishing.
4. Keep the transcript information inside the document (the publisher's wording; clarify the exact metadata it expects before a new offline distribution format).
5. Notify the source about any note on the translation.
6. Update the translation according to the latest version issued by QuranEnc.com.
7. Do not include inappropriate advertisements when displaying translations of the meanings of the Noble Quran.

The public page expressly permits downloading and republication subject to these conditions. It does not present a standard Creative Commons licence identifier for every translation edition, nor does the terms page provide a separate explicit statement about commercial application packaging. Therefore this review treats exact-edition republication as conditionally permitted under the listed terms, but does not claim blanket commercial clearance for every translator or future monetized product. Seek written clarification from QuranEnc before monetization or a large offline redistribution.

### Current Athaar implementation

The current repository uses:
- Catalogue endpoint: GET https://quranenc.com/api/v1/translations/list?localization=ar
- Language-specific catalogue endpoint: GET https://quranenc.com/api/v1/translations/list/{language}?localization=ar
- One-ayah endpoint: GET https://quranenc.com/api/v1/translation/aya/{translation_key}/{sura_number}/{ayah_number}

The implementation in `lib/features/quran_study/data/quran_study_repository.dart` and the Quran study UI now:
- Requests the live catalogue and preserves each edition's key, title, language, version, description and direction.
- Lets the user select an edition without downloading its corpus.
- Checks local availability only when a translation is opened; if absent, it displays an explicit install action.
- On user confirmation, downloads all 114 surah responses for that exact edition key/version in small concurrent batches, validates ayah counts, sequence, text and coordinates, and stores original JSON in app-private storage.
- Reports completed surahs and actual received bytes, supports cancellation and retry, resumes by reusing completed valid surahs, and serves installed text locally without network access.
- Keeps each publisher version in a separate directory so the older edition remains usable.

The study UI shows QuranEnc as the source and identifies the selected edition's description/version. Preserve that behavior. Do not infer a translator name if the catalogue does not provide it, and do not treat the Arabic text field returned alongside a translation as Athaar's canonical Quran text; the canonical Arabic remains the separately approved Tanzil Uthmani source.

### Conditions for each edition before production release

- Select one exact edition and record its key, title, language, translator/editor where available, version, last-update value and publisher/source URL.
- Preserve all translation wording and footnotes byte-for-byte or text-for-text; no paraphrasing, normalization, correction or trimming.
- Retain QuranEnc attribution, version and transcript/source information in the exported/bundled document and the About/source panel.
- Build an update process that checks the catalogue and refreshes the exact edition when a new version is published.
- Include a way to submit notes/corrections to the source; do not silently edit publisher text in Athaar.
- Do not place inappropriate advertisements adjacent to translation text.
- Do not add every available language/edition automatically: each selected resource needs its own metadata and a test fixture for coordinate coverage.
- For a paid/commercial version, obtain written confirmation that the chosen edition and app distribution arrangement are covered by the publisher's terms.

## 3. Al-Jami' Al-Wajiz — exact Arabic tafsir edition

### Source and permission

- Work: Al-Jami' Al-Wajiz fi Tafsir Ay al-Kitab al-Aziz.
- Author: Sheikh Dr. Ayman Fathih Al-Amer.
- Author's source repository: https://github.com/yamanamr/quran-tafsir-jami-wajiz
- Exact author licence file: https://github.com/yamanamr/quran-tafsir-jami-wajiz/blob/main/LICENSE
- Licence: Creative Commons Attribution-NoDerivatives 4.0 International (CC BY-ND 4.0).
- Author repository revision reviewed: 9ebcb53f813f538aa0d5ed483d67ac7cc7f67660 (checked 2026-12-01).
- Canonical runtime source: the author's own repository at pinned revision `9ebcb53f813f538aa0d5ed483d67ac7cc7f67660`.
- The implementation downloads the four verified JSON assets directly from that immutable author-repository revision; no third-party mirror is used as runtime source or licensing authority.

The author's actual LICENSE file states that the work may be shared/copied and redistributed in any medium or format, for any purpose, including commercially, provided appropriate credit is given and a link to the licence is supplied. The NoDerivatives condition prohibits distributing a remixed, transformed or otherwise modified version. The Arabic summary in the licence file repeats that the tafsir may be copied and redistributed, including commercially, provided the author's source is credited and the text itself is not modified.

The author's repository and its own LICENSE file are the sole provenance and rights basis used by Athaar. A third-party API mirror is not used for the tafsir content, and its software or dataset licence is not relied upon.

### Current Athaar implementation

The current repository downloads the complete, pinned JSON pack directly from the author's immutable Git revision. It does not request tafsir from a third-party mirror.

The implementation in lib/features/quran_study/data/quran_study_repository.dart:
- Pins the author's immutable Git revision and exact file byte lengths/Git blob SHA-1 digests.
- Does not download when the tafsir tab is opened; the user explicitly starts the complete offline-pack download.
- Stages each file, verifies its digest and JSON structure, and uses a backup/rollback rename so a failed replacement cannot destroy the last known-good file.
- Validates the complete 6,228-record corpus, unique coordinates and 114 surah introductions before marking the pack ready.
- Reads installed files locally and never fabricates missing coordinates.

The study screen attributes the author, names the edition and licence, and links to the author's licence file.

### Required presentation conditions

1. Display the author's name and exact work title.
2. Link the CC BY-ND 4.0 licence and author's source repository.
3. Preserve the tafsir text verbatim. Do not paraphrase, summarize, translate, normalize, remove punctuation, truncate, merge or rearrange the actual text.
4. Do not distribute a modified version. UI-only layout and line wrapping must not change the underlying text content.
5. Do not imply the author endorses Athaar.
6. If an ayah is missing or the source is unavailable, show an explicit unavailable state; do not insert generated tafsir.
7. Recheck the author's licence and the pinned source release before changing the version or using another mirror.

**Final permission decision (2026-12-09):** the exact Al-Jami' Al-Wajiz tafsir text is approved for verbatim redistribution and offline copies under the author's explicit CC BY-ND 4.0 grant, including the licence's stated commercial permission. The permission requires author attribution and a licence link, and prohibits distributing modified material. Athaar now supports explicit user-initiated download of the complete pack from the pinned author repository revision, with integrity validation and rollback-safe replacement. Keep the tafsir separate from canonical Tanzil Quran text. Do not bundle a transformed, shortened, paraphrased or normalized tafsir.

## 4. QUL tafsir resources — each item needs its own rights evidence

QUL resource directory: https://qul.tarteel.ai/resources/tafsir  
QUL FAQ: https://qul.tarteel.ai/faq  
QUL states that it does not currently provide an API; resources are downloaded in formats such as JSON and SQLite. Its FAQ says that QUL resources vary in copyright status and each resource's author licence must be reviewed. It also says commercial projects may use data only after reviewing the exact resource's licence. The QUL resource catalogue warns that its content originates from external sources and can be incomplete or contain errors.

The following resource-level records remain blocked:

| Resource | QUL licence page | Finding | Decision |
|---|---|---|---|
| Tafsir Muyassar Arabic, resource 38 | https://qul.tarteel.ai/resources/tafsir/38/licence | The resource page states: “We don't have copyright information for this resource.” | BLOCKED |
| Tafseer Al-Saadi Arabic, resource 24 | https://qul.tarteel.ai/resources/tafsir/24/licence | The previous resource-specific review found no copyright information on its licence page. The QUL general FAQ is not a substitute for permission from the rights holder. | BLOCKED |
| Arabic Al-Mukhtasar, resource 251 | https://qul.tarteel.ai/resources/translation/251/licence | The current licence page states: “We don't have copyright information for this resource.” | BLOCKED |

The QUL catalogue lists these as downloadable resources, but download availability is not a rights grant. Do not copy, bundle, cache, mirror or re-host any of these three resources until the actual rights holder or publisher supplies written permission or an exact licence that covers Athaar's intended distribution. Do not treat QUL's own software licence, a third-party API wrapper, or a package's MIT licence as a licence to the tafsir text.

If permission is obtained later, keep a separate resource record for each edition and preserve its exact source, title, author/editor, licence, attribution, version, update policy, allowed offline use, commercial status and takedown contact.

## 5. Quran Foundation content — future option with a strict sync boundary

Official sources:
- Developer Terms: https://api-docs.quran.foundation/legal/developer-terms/
- Content API v4: https://api-docs.quran.foundation/docs/content_apis_versioned/4.0.0/content-apis/
- Content Sync guide: https://api-docs.quran.foundation/docs/tutorials/content-sync/getting-started/
- FAQ: https://api-docs.quran.foundation/docs/tutorials/faq/

QF allows Quran Foundation Content to appear as part of an application's end-user experience, including commercial/freemium apps subject to the Developer Terms. It does not allow selling, sublicensing or redistributing QF Content or raw API data as a dataset, download, API or content package.

For an item available through Content Sync, that is the only permitted route to acquire and maintain its offline copy. The app must apply available changes and sync at least every seven days when connectivity permits. The Terms do not allow building an offline bundle from ordinary Content API responses and do not allow putting QF raw content into a public repository/package. QF requires appropriate source/edition credit, and the Terms prohibit use of QF content to train, fine-tune, evaluate or otherwise develop AI/ML models.

QF is therefore a possible future online or Content-Sync source if Athaar adopts its official access and sync architecture. It is not a justification for copying a tafsir from another public endpoint or bundling a QF API response.

## 6. Content, integrity and legal guardrails

- Keep canonical Quran Arabic, full-ayah translation, tafsir, morphology and word-level explanations as separate resource types.
- Never modify, merge, summarize, translate or "correct" a published tafsir or translation without a separate permission basis.
- Never invent a missing translation, footnote, tafsir paragraph, source citation or author attribution.
- Display the exact source/edition/version and a clear unavailable state.
- Keep publisher content distinct from Athaar UI labels and user notes.
- Before a new resource is shipped, record its stable ID, title, content type, author/translator/editor, rights holder, exact edition/version, source URL, retrieval date, SHA-256 if a file is acquired, licence/permission URL, allowed uses (online display, offline cache, bundle, redistribution, commercial use, modifications), attribution and takedown/update requirements.
- If a licence is absent, unclear, withdrawn or conflicts with an intended use, mark the resource BLOCKED.

## 7. Open actions

- [x] Keep QuranEnc edition selection and publisher metadata; install an exact selected edition only after explicit user action, preserving version/footnotes and source attribution.
- [ ] Clarify the publisher's phrase “transcript information” and request written confirmation for the chosen QuranEnc edition before monetized distribution.
- [x] Provide resumable per-surah QuranEnc installation with local reuse, progress, cancellation and retry.
- [x] Keep Al-Jami' Al-Wajiz pinned to the author's repository revision; preserve author credit and CC BY-ND 4.0 link.
- [ ] Do not embed QUL resources 38, 24 or 251 without resource-holder permission.
- [ ] If QF is adopted, obtain official app access and implement Content Sync for any offline-enabled resource; do not make a static copy from the regular API.

## 8. Sources reviewed

All public pages cited in this dossier were checked on **2026-12-01**. Exact resource rights may change; recheck the source before changing the edition or shipping a new build.

- QuranEnc API and edition metadata: https://quranenc.com/en/home/api/terms
- QuranEnc translation terms: https://quranenc.com/en/home/about/terms-of-use
- Quran Foundation Developer Terms: https://api-docs.quran.foundation/legal/developer-terms/
- Quran Foundation Content Sync and FAQ: https://api-docs.quran.foundation/docs/tutorials/content-sync/getting-started/ and https://api-docs.quran.foundation/docs/tutorials/faq/
- QUL resource catalogue and FAQ: https://qul.tarteel.ai/resources/tafsir and https://qul.tarteel.ai/faq
- QUL Tafsir Muyassar resource 38 licence: https://qul.tarteel.ai/resources/tafsir/38/licence
- QUL Tafseer Al-Saadi resource 24 licence: https://qul.tarteel.ai/resources/tafsir/24/licence
- QUL Arabic Al-Mukhtasar resource 251 licence: https://qul.tarteel.ai/resources/translation/251/licence
- Al-Jami' Al-Wajiz author source and licence: https://github.com/yamanamr/quran-tafsir-jami-wajiz and https://github.com/yamanamr/quran-tafsir-jami-wajiz/blob/main/LICENSE


## 6. Final offline-rights disposition — 2026-12-06

- **Al-Jami' Al-Wajiz:** the author's exact repository LICENSE confirms CC BY-ND 4.0 and expressly permits redistribution in any medium/format for any purpose, including commercial use. Offline copies are legally permitted if the text remains unmodified and attribution/licence conditions are preserved. Athaar has not yet implemented persistent offline storage for tafsir; the UI must not claim that it has.
- **QuranEnc translations:** offline republication is conditional on the exact edition and all publisher terms; no blanket offline bundle is approved until a specific edition and its update process are selected.
- **Quran Foundation tafsir/word-by-word resources:** if an item is available through Content Sync, Content Sync is the only permitted route for offline copies and must be refreshed at least every seven days when connectivity permits. Ordinary API responses must not be used to build offline copies. See https://api-docs.quran.com/legal/developer-terms/ and https://api-docs.quran.foundation/docs/tutorials/content-sync/getting-started/.
- **QUL Tafsir Muyassar Arabic, Al-Saadi Arabic and Arabic Al-Mukhtasar:** remain blocked because their resource-specific rights records do not establish a redistribution licence.
- **Arabic word-by-word meanings:** no approved edition identified. Quran Foundation's currently published word-by-word translation language list does not include Arabic; QAC is morphology/English gloss and is not an Arabic lexical dictionary. Do not substitute generated glosses.
