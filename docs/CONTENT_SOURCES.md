# Athaar content sources and licensing register

**Last reviewed:** 2026-12-09  
**Purpose:** Record which religious text, tafsir, translation, font, layout, audio, and other content sources may be used in Athaar.

This document is a conservative engineering decision register, not legal advice. A source is not cleared merely because it is publicly downloadable, appears in a permissively licensed repository, or is used by another Quran app.

## Status meanings

- **APPROVED:** The exact source/version and intended Athaar use are supported by a documented license/permission and required notices are defined.
- **CONDITIONALLY APPROVED:** The source may be used only within explicit conditions. The implementation must enforce those conditions.
- **RESEARCH REQUIRED:** A source is useful for discovery but the exact resource rights are not yet verified.
- **BLOCKED:** Do not copy, bundle, redistribute, train on, or use the resource until written permission or a suitable license is obtained.
- **REJECTED:** Do not use this candidate for Athaar.

## 1. Quran Arabic text

### Primary offline candidate — Tanzil Quran Text, Uthmani v1.1

**Status: APPROVED FOR VERBATIM IN-APP USE, subject to the conditions below.**

- Source: https://tanzil.net/download/
- License/terms: https://tanzil.net/docs/Text_License
- Edition shown by the source: Uthmani, version 1.1.
- Terms allow verbatim copies and use in any website or application.
- The text must not be changed.
- Clearly identify Tanzil Project as the source and provide a link to tanzil.net so users can follow updates.
- Preserve the complete copyright/license notice provided with the downloaded text in every copy or file containing a substantial portion.
- Do not silently normalize, rewrite, remove diacritics, change pause marks, merge tokens, or modify the canonical Arabic field.
- Search normalization must be calculated and stored in a separate field/index; it must never replace or overwrite the canonical Quran text.
- The exact downloaded version, options, file hash, retrieval date, and preserved notice must be recorded in a content manifest before implementation.
- Do not mix Quran text with UI labels or other text in a way that could be mistaken for Quran text.

Tanzil's published terms explicitly permit use in apps while requiring unchanged text, attribution, and a source link. This makes it a better fit for the first offline bundle than the Quran Foundation API data.

### Quran Foundation Content APIs

**Status: NOT APPROVED AS A STATIC APP BUNDLE. ONLINE USE ONLY AFTER API/TERMS REVIEW.**

- API documentation: https://api-docs.quran.foundation/
- Developer terms: https://api-docs.quran.com/legal/developer-terms/
- Quran Foundation permits display within the end-user application subject to its terms.
- Its developer terms restrict caching/storage beyond one week unless an expressly permitted offline-sync exception applies.
- Raw QF content or API data must not be separately redistributed as a dataset, download, package, or public repository asset.
- Do not use Quran Foundation content as a prepackaged static Quran database in the app.
- If an online integration is considered later, implement the applicable Content Sync requirements, refresh/retention controls, required attribution, privacy policy obligations, and rate limits.
- Quran Foundation content must not be used to train, fine-tune, evaluate, or otherwise develop an AI/ML model under the current developer terms.

Do not combine the Tanzil offline dataset with Quran Foundation data unless a separate architecture and source-integrity review approves that exact combination.

## 2. Translations of meanings

**Status: APPROVED FOR LIVE DISPLAY AND SELECTED-EDITION PRIVATE OFFLINE DOWNLOAD, SUBJECT TO THE PUBLISHER'S SEVEN CONDITIONS AND EXACT EDITION METADATA.**

- QuranEnc provides a live translation catalogue and individual ayah/footnote endpoints.
- The app displays translation title, language, version, edition description, direction and publisher-provided footnotes.
- Each translation remains a separate work with its own translator/publisher and use conditions. The catalogue endpoint is not a blanket redistribution licence.
- No translation corpus is bundled in the installer. Selecting an edition only selects it for display; it does not download the corpus. The user must press the explicit download action. Athaar then downloads the 114 surah responses, shows completed-surah progress and actual bytes received, supports cancellation/retry, stores original JSON in app-private storage under the exact key/version, and reuses it offline.
- Keep the exact publisher text and footnotes unchanged and show QuranEnc plus the edition metadata beside the text.
- When the catalogue reports a newer version, keep the previous local edition available while downloading the new version; do not silently rewrite the publisher's content.

The current runtime is user-initiated for offline installation. Opening the translation tab or changing the selected edition must never trigger a corpus download. The exact selected edition remains subject to its own publisher terms and attribution.

## 3. Word-by-word meanings and morphology

**Status: BLOCKED FOR ARABIC WORD-BY-WORD MEANINGS — no verified Arabic lexical edition is approved for Athaar.**

### Quranic Arabic Corpus (QAC)

- Source: https://corpus.quran.com/
- Download page: https://corpus.quran.com/download/default.jsp
- The corpus provides morphology, syntax, grammatical features, and contextual English glosses; it is not an Arabic word-meaning dictionary.
- The download page labels version 0.4 under the GNU public license and allows verbatim copying with attribution, a corpus link, and preservation of the complete notice.
- The QAC FAQ separately describes the corpus as research/non-commercial-use material. Because Athaar's intended distribution may be commercial, the QAC dataset is **not approved for bundling or use in Athaar** without written permission that expressly covers the intended product.
- Do not present its English gloss as Arabic lexical meaning, and do not transform its annotations.
- Do not use a generated Arabic gloss as a substitute for a reviewed lexical source.

### Quran Foundation word-by-word resources

- Quran Foundation Content Sync documents separate `word_by_word_translations` and `word_by_word_transliterations` groups.
- These resources may be considered for live/synced display only after Athaar obtains the required API access and implements the Content Sync lifecycle, attribution, privacy obligations, rate limits, and at-least-every-seven-days refresh when online access is available.
- Quran Foundation content must not be scraped, bulk-exported, put into a static app dataset, or used to train/evaluate AI models.
- The currently published Quran Foundation FAQ lists word-by-word translation resources for English, Bengali, Chinese, French, Hindi, Indonesian, Ingush, Malayalam, Persian, Sindhi, Tamil, Turkish and Urdu; it does not list an Arabic word-meaning edition. Re-check the live production catalogue before future selection.
- The exact language, edition, word coverage, rights holder, and Arabic-meaning availability must be confirmed from the production resource catalogue before selecting an edition.
- Keep the existing verbatim Tanzil Quran text as the canonical Arabic display; word-level meanings are a separate explanatory layer and must never replace Quran text.

### Release decision

- Do not ship an invented or AI-generated word-meaning dataset.
- QAC is not approved for the current Athaar product; the non-commercial research limitation and the mismatch with Arabic lexical meanings make it unsuitable without written permission.
- Arabic word meanings remain blocked until a named rights holder grants a licence covering app distribution and a qualified Arabic/Quran reviewer approves the exact edition.
- Word selection must map to the canonical surah/ayah/word coordinate; if mapping confidence is uncertain, show no gloss rather than the wrong word's meaning.

## 4. Tafsir and Quranic commentary

**Status: THE EXACT AL-JAMI' AL-WAJIZ EDITION IS LICENSED FOR VERBATIM REDISTRIBUTION, INCLUDING OFFLINE COPIES; ATHAAR OFFERS AN EXPLICIT USER-INITIATED DOWNLOAD AND RETAINS THE VERIFIED PACK LOCALLY. OTHER QUL EDITIONS REMAIN BLOCKED.**

### Selected edition — Al-Jami' Al-Wajiz (offline redistribution rights cleared)

- Work: Al-Jami' Al-Wajiz fi Tafsir Ay al-Kitab al-Aziz.
- Author: Sheikh Dr. Ayman Fathih Al-Amer.
- Author's source repository and explicit text licence: https://github.com/yamanamr/quran-tafsir-jami-wajiz
- Licence: CC BY-ND 4.0, from the author's own repository `LICENSE` file.
- The author licence expressly permits copying and redistribution in any medium/format and for any purpose, including commercial use, provided the author is credited, the licence is linked, and the work is not distributed in a modified form.
- Canonical source and distribution: the author's own repository `yamanamr/quran-tafsir-jami-wajiz`, pinned to revision `9ebcb53f813f538aa0d5ed483d67ac7cc7f67660`. No third-party mirror is used as a runtime or licensing authority.
- The user explicitly starts installation. Athaar downloads the three ayah JSON shards and the 114-surah introduction file (27,556,028 bytes; approximately 27.6 MB decimal / 26.3 MiB), verifies exact Git blob hashes and byte sizes, and retains the unchanged originals in app-private storage. The pack contains 6,228 ayah records; missing coordinates are shown as unavailable rather than invented.
- The study screen separates pack availability from reading. Opening a tafsir tab checks local availability only and never starts a download.
- Download uses staged `.part` files, integrity validation, per-file backup/rollback, progress reporting, cancellation and retry. A previous valid file is not deleted before its replacement passes verification.
- Preserve the exact tafsir text, author/work attribution, source revision and CC BY-ND licence link; do not abridge, normalize, paraphrase, or modify the text.
- The source JSON also carries Quran ayah text; that field has its own Quran-text provenance and must not replace Athaar's canonical Tanzil text. Keep the tafsir and canonical Quran text as separate fields.
- The app verifies the returned surah/ayah coordinates and displays the text verbatim.
- The study screen identifies the work, author, pinned version and CC BY-ND 4.0, and links to the author's licence.
- Do not modify, paraphrase, normalize, or redistribute a modified version of this text. Preserve attribution and licence information.

### Other editions and offline use

- QUL is a resource discovery catalogue, not a blanket license for every tafsir.
- QUL Tafsir Muyassar Arabic (resource 38), Tafseer Al-Saadi Arabic (resource 24), and Arabic Al-Mukhtasar (resource 251) remain BLOCKED for embedding because their resource-specific pages do not provide adequate copyright information.
- Do not copy tafsir databases from Quran Offline Mobile until the exact QUL resource records and terms are checked.
- The MIT licence in the QUL software repository covers its software, not third-party tafsir text.
- The author's CC BY-ND 4.0 grant clears verbatim redistribution of this exact tafsir edition for offline use. The app requires an explicit download action and verifies the complete pinned pack before marking it available offline.
- Do not turn commentary into AI-generated religious guidance. Any future explanatory layer requires a reviewed content policy and reliable citations.

The detailed edition-level decision and sources are recorded in `docs/content-reviews/tafsir-translations.md`. A missing licence field or “copyright information unavailable” remains BLOCKED until the actual rights holder gives permission.

## 4. UI font — Cairo

**Status: RIGHTS APPROVED UNDER SIL OFL 1.1; NOT YET INTEGRATED INTO THE APP.**

- Source: https://github.com/Gue3bara/Cairo
- License: SIL Open Font License 1.1.
- Use for normal Arabic/Latin interface typography.
- The upstream repository contains `OFL.txt` and `AUTHORS.txt`; include both with the exact font binary when it is integrated.
- Pin the upstream revision and exact TTF SHA-256 before adding it to the app bundle. Until then, keep the existing system/fallback UI font; do not claim Cairo is currently shipped.
- Do not sell the font file by itself.
- Do not apply Cairo as a substitute for a verified Quran script font unless Quran rendering is separately validated.

## 5. Quran script font and Mushaf layout

### King Fahd Glorious Quran Printing Complex (KFGQPC)

**Status: EXACT ASSET/REDISTRIBUTION REVIEW REQUIRED FOR THE QCF BUNDLE CURRENTLY USED BY ATHAAR.**

- Official source: https://qurancomplex.gov.sa/mushaf-printing
- Official developer platform announcement: https://qurancomplex.gov.sa/مجمع-الملك-فهد-لطباعة-المصحف-الشريف-يتيح-منصة-لخدمة-مطوري-برمجيات-القرآن-الكريم-وعلومه/
- The Complex's published rights for its digital Madinah Mushaf edition permit use in computer programs/software and digital publishing, in addition to other listed uses.
- Use only the exact asset downloaded from an official Complex source or a verified official distribution.
- Preserve original files unchanged unless the specific official terms permit a particular transformation.
- Record exact file, version, hash, source URL, and the downloaded rights statement before bundling.
- The official page distinguishes digital software uses from certain physical Mushaf printing/sale restrictions. Athaar is a digital app, not a printed Mushaf publishing business.

### Athaar's pinned renderer package — qcf_quran_plus 0.1.1

**FINAL DECISION: BLOCK THE PACKAGE'S EMBEDDED ASSETS FROM PUBLIC/STORE RELEASE UNTIL EVERY FILE IS VERIFIED.**

- Package repository: https://github.com/hussein12347/qcf_quran_plus
- The repository's MIT `LICENSE` covers package code. Its `pubspec.yaml` includes `assets/fonts/`, `assets/fonts/qcf_tajweed/`, and `assets/surah_banner.png`; the repository does not provide a separate file-by-file licence/provenance manifest for those assets.
- The README describes the fonts as official QCF assets, but that claim alone does not prove that the exact binaries in this package are byte-identical to files distributed by KFGQPC or carry the official embedded end-user licence.
- KFGQPC's official digital Mushaf resources are permitted for software/digital use under the Complex's published usage statement. That general permission does not prove the provenance of these particular package files.
- Do not distribute the current package's fonts/banner/page assets in a public/store build until each binary is mapped to an official KFGQPC source or replaced by an official download, its embedded licence is inspected, its SHA-256 is pinned, and the complete rights notice is shipped.
- The MIT package code may be used subject to MIT terms; it must not be represented as licensing the third-party Quran fonts or page assets.

### QUL QPC V2/V4, SurahNameV2, glyph and page-font assets

**Status: RESEARCH REQUIRED.**

- QUL provides several script/font and Mushaf layout resources.
- Each record has its own rights and data provenance.
- Do not assume that the KFGQPC rights automatically cover every QUL-created glyph, page layout, font conversion, or image set.
- Prefer the official KFGQPC file where it satisfies the rendering needs; otherwise complete the QUL resource-level rights review first.

## 6. Recitation audio

### AlQuran Cloud / Islamic Network CDN

**Status: USER-REQUESTED STREAMING AND PRIVATE OFFLINE DOWNLOADS APPROVED FOR PERSONAL/EDUCATIONAL LISTENING ONLY, SUBJECT TO CURRENT TERMS.**

- Current terms: https://alquran.cloud/terms-and-conditions (last updated 2026-11-13).
- The provider allows streaming, embedding and downloading recitations for personal and educational use and asks clients to cache audio on their side.
- Every recording remains copyrighted by its reciter/rightsholder. In a commercial product, a reciter may ask for removal.
- Athaar can stream a selected ayah online and download a complete surah when the user explicitly requests it.
- Offline files are stored only in Athaar's private app support directory on the device; no export/share action, cloud upload, mirroring, re-hosting, repository storage or app-bundle audio is allowed.
- The user may download one surah or all 114 surahs for a selected reciter, retry failures and delete an individual surah or all files for that reciter.
- The UI identifies the reciter, edition ID and AlQuran Cloud / Islamic Network. Withdrawn/unavailable recordings are removed or disabled.
- Do not use audio for model training or evaluation.
- Re-review rights before subscriptions, ads, paid features, commercial distribution or any other use beyond personal/educational listening.

API endpoints:
- Edition catalogue: `GET https://api.alquran.cloud/v1/edition?format=audio&language=ar&type=versebyverse`
- Ayah audio metadata: `GET https://api.alquran.cloud/v1/ayah/{surah}:{ayah}/{edition}`
- Complete surah audio: `https://cdn.islamic.network/quran/audio-surah/{bitrate}/{edition}/{surah}.mp3`

### EveryAyah

**Status: BLOCKED UNTIL RECORDING-SPECIFIC RIGHTS ARE DOCUMENTED.**

- Website: https://everyayah.com/
- A public MP3 URL or availability for download is not proof of a distribution license.
- Do not bundle, cache for redistribution, mirror, or use as an alternative production source until rights for each recording are established.

### QUL recitation resources

**Status: RESEARCH REQUIRED.**

- Review each exact resource/reciter and its rights holder, licence, allowed uses, attribution, caching, offline download, commercial-use conditions and withdrawal rules.
- The QUL software licence does not automatically license audio assets.
- Do not use a recitation as model-training material merely because it is downloadable.

## 7. AI datasets and recitation assessment

- Audio used for playback is not automatically licensed for model training, evaluation, voice identification, or biometric processing.
- Do not train on Quran Foundation content under its developer terms.
- The Sanad research repository uses AGPL-3.0. It is a research reference only; do not copy its code into Athaar without a deliberate open-source licensing decision.
- Any speech model dataset must have its own rights, consent, intended-use, and redistribution review.
- Model evaluation must use authorized recordings and qualified human review. Publicly available recordings are not automatically a permitted benchmark.

## 8. Source attribution inside Athaar

Add a “Sources and licenses” screen before the first public release. It must display, for every shipped content asset:

- Source/provider name.
- Author, translator, reciter, or rights holder where known.
- Exact edition/version.
- License/permission and source link.
- Required copyright notice and attribution.
- Any meaningful use limitation.

Attribution strings must come from the approved content manifest, not be hard-coded ad hoc across screens.

## 9. Content approval record

No content asset may move into the production bundle until it has a resource-level record with:

- Stable source ID.
- Title and content type.
- Author/translator/reciter/rights holder.
- Exact edition/version/file.
- Canonical source and download URL.
- Retrieval date and SHA-256.
- License identifier and license URL or written permission reference.
- Allowed uses: display, offline bundle, user download, server hosting, commercial use, adaptation, AI processing.
- Required attribution and takedown contact.
- Review state and reviewer.

A changed file hash or source edition requires a new review. Unknown, disputed, or withdrawn rights switch the resource to BLOCKED.


## 7. Adhkar and supplications — OpenDua / Hisn al-Muslim

**Status: APPROVED FOR THE PINNED DATASET v0.0.4 UNDER CC BY 4.0, WITH ATTRIBUTION.**

- Dataset: https://opendua.org/v0.0.4/catalogue.json
- Project and methodology: https://opendua.org/methodology
- Data licence: https://opendua.org/licence/data
- Collection: Hisn al-Muslim by Sa'id ibn Ali ibn Wahf al-Qahtani.
- Pinned release: OpenDua dataset v0.0.4, 267 entries across 132 chapters.
- Licence covers OpenDua's independently authored English, transliteration, editorial metadata and dataset structure. OpenDua makes no ownership claim over the underlying Quranic, hadith or supplication texts.
- Athaar imports Arabic recitation/instruction text into its local Drift database on first successful online launch; after import the library is available offline. If the first import cannot complete, the app keeps working and retries on a later launch.
- Stable OpenDua entry IDs are used for local records. User progress and favourites are preserved on dataset refresh.
- Only actual recitation text is presented as dhikr; instruction and narration blocks are not mislabelled as recitations. All 132 chapters are retained, including chapter 81; its invocation is shown under the neutral Arabic category “أذكار الأسرة والحياة الزوجية”. OpenDua entries remain `unreviewed` in the database until Athaar completes independent scholarly review; `source_verified` remains false.
- OpenDua audio is not bundled or streamed by this integration.
- Required attribution in About: “OpenDua dataset v0.0.4 (https://opendua.org), by Ihsan Labs at the Human Development Fund. Based on Hisn al-Muslim by Sa'id ibn Ali ibn Wahf al-Qahtani. OpenDua editorial text, dataset structure and the recitation by Muhammad Jumah are licensed CC BY 4.0. OpenDua makes no ownership claim over the underlying religious texts.”


## 8. Tasmi speech model — Abdou/quran-asr-small

**Status: APPROVED FOR EXPLICIT USER-DOWNLOADED MODEL WEIGHTS ONLY; TRAINING-DATA RIGHTS REMAIN SEPARATE.**

- Model repository: https://huggingface.co/Abdou/quran-asr-small
- Pinned revision: `0c2744b9b05c9a9f50f9c0eab4f6c7f9e2a1a9d7`
- Model weights license: MIT, as declared by the upstream model card.
- The upstream card separately states that training data retains its own terms; tlog is identified as CC-BY-4.0. The model-weight MIT license must not be represented as a license for all training data.
- Athaar downloads the model only after explicit user action into app-private storage. It is not bundled in the application package.
- Do not redistribute the training datasets or claim ownership/permission beyond the model-weight license.
- Tasmi output is assistive and approximate. It must not be represented as a definitive tajwid judgement, religious ruling, or replacement for qualified teacher review.
- Re-check the upstream model card and pinned revision before changing the model or shipping a new model artifact.


## 6. Bundled Arabic fonts and lexicon alternatives

### Cairo UI font and Amiri reading-text fallback

**Status: APPROVED AND BUNDLED.**

- Cairo variable font 3.130 is sourced from Google Fonts, with upstream commit `73d16933c6a0f341c27a69e401da83dcb0d53114`, under SIL OFL 1.1.
- Amiri 1.002 is sourced from Google Fonts, with upstream commit `04d40ee68cc6b8cb6870eca81a8a7451165aa95a`, under SIL OFL 1.1.
- Exact binary files and full OFL notices are included in `assets/fonts/`.
- Cairo is the application UI family; Amiri is used only for the plain-text Quran reading surface.
- Amiri is not a substitute for the QCF page-font encoding/layout and does not certify Madinah Mushaf fidelity.

### Arabic lexicon — Wiktionary Arabic edition, on-demand cache

**Status: IMPLEMENTED FOR USER-INITIATED PER-WORD LOOKUP AND PRIVATE OFFLINE REUSE.**

- Source: https://ar.wiktionary.org/
- Runtime API: MediaWiki Action API on `ar.wiktionary.org/w/api.php`.
- Content license: Wiktionary text is available under CC BY-SA 4.0 and GFDL; Athaar displays source attribution and the CC BY-SA 4.0 licence link with every entry.
- Athaar fetches a single word only after the user explicitly taps the dictionary action on a selected Quran word. It stores the original API response unchanged in app-private storage, keyed by a SHA-256 digest of the normalized lookup term.
- The same word is served from local storage on subsequent requests and after app restart; no full dictionary archive is downloaded at launch.
- The API response retains the source page title, revision ID and timestamp when provided. The UI links to the original Wiktionary page and identifies the source as community-contributed.
- This is a general community lexicon, not tafsir, a fatwa, or an authoritative Quranic word-by-word explanation. Do not infer a Quran-specific meaning from a general dictionary entry.
- Missing, ambiguous or empty entries are shown as unavailable. Athaar must not fabricate a definition or substitute generated text.
- Wiktionary-derived content remains subject to attribution and share-alike obligations. Do not merge it into a separately relicensed proprietary dictionary.

### Kaikki / Wiktextract bulk extraction — not installed

- Source: https://kaikki.org/dictionary/Arabic/
- The processed Arabic JSONL download is listed at approximately 827.9 MB and is extracted from Wiktionary.
- The data inherits Wiktionary's CC BY-SA and GFDL terms.
- Athaar does not bundle or automatically download this large archive. The per-word API cache above is the smaller, user-directed alternative.

### Other candidates

- Qabas: 58K lemmas and morphology; CC BY-ND 4.0. It can be considered only as an unmodified source dataset with prominent author/article credit. It does not copy the underlying copyrighted dictionary glosses; do not present it as a full definitions corpus.
- The Ten Arabic Dictionaries Mendeley dataset is CC BY 4.0 but focuses on roots/derivations; it is supplementary morphology data, not a substitute for lexical definitions.


## Reader renderer and page metadata — 2026-12-10

- Quran text remains the bundled, verbatim Tanzil Uthmani v1.1 payload (114 surahs / 6,236 ayahs).
- The payload records the Tanzil metadata source URL and SHA-256 `8867c1d88191472adec9db694b3cd9f135b1a2ef580574d32cf888dcb22c5c7a`. Its per-ayah `pageNumber` field covers all 604 logical page groups; the adapter validates monotonicity and complete coverage at startup.
- The reader uses Amiri Quran Regular 1.003 under SIL OFL 1.1, bundled with its full notice and SHA-256 `5594121cfcd33d05ea4635b7908d15c0eced0c91aa06469a95354b3369ca2949`.
- The former QCF package and its unverified page-font assets are excluded from the app dependency graph and build. The old asset record remains BLOCKED as historical provenance; no rights are claimed over those files.
