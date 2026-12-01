# Quranpedia Official Offline Dumps — Rights & Content Review

**Review date:** 2026-12-02  
**GitHub issue:** #59  
**Source reviewed:** Official Quranpedia API and versioned dump catalogue, dump version **2026-11-30**  
**Decision:** **CONDITIONAL CANDIDATE** for selected classical tafsir resources embedded inside Athaar; **NOT APPROVED** as a blanket source for all translations, contemporary works, morphology, or word-by-word lexical meanings.  
**Scope:** Source/license review only. No dataset, Quran text, tafsir, translation, morphology, font, or audio payload was downloaded or committed.

## 1. Why this source is relevant

Quranpedia (الموسوعة القرآنية), operated by OsoulCenter, publishes official versioned JSON dumps with checksums. The dump page describes:
- `core-all.zip`: approximately **52.5 MB**, containing Quran text, surah information, ayah services and indexes, but excluding per-book content files.
- `complete-all.zip`: approximately **1,020.2 MB**, containing the full catalogue and all per-book content.
- **147 tafsir book files**, approximately **897.7 MB** combined.
- An ayah-services group containing an Arabic `meanings.json.gz` file labelled **غريب القرآن — معاني كلمات كل آية** (731 KB), a morphology file (3.5 MB), and other services.

This gives Athaar a plausible route to selected offline tafsir without bundling the entire catalogue. The full archive is not a suitable first-release package by default; select and validate individual resources.

Official pages:
- Dumps: https://api.quranpedia.net/dumps?lang=en
- API documentation and usage policy: https://api.quranpedia.net/
- Exact dump license: https://api.quranpedia.net/dumps/LICENSE.md

## 2. License terms — what is actually permitted

The official `LICENSE.md` for dump version **2026-11-30** states:
- Classical works included in the data (Quran text in its canonical readings and classical tafsirs) are shared heritage; the license says no one claims ownership of those works.
- Quranpedia claims its own contribution in digitization, structure, verification, diacritical correction (dabt), linking and metadata.
- Translations and contemporary works remain the intellectual property of their respective authors and publishers.
- Use inside apps, websites, bots and research tools is free and does not require attribution. A visible Quranpedia link is appreciated.
- Republishing the data itself, in full or in part, as a downloadable database/dataset requires crediting Quranpedia.net with a link and stating the dump version.
- The data is continuously corrected; consumers who distribute a copy are responsible for keeping it current.
- The general Quranpedia license does **not** override third-party licenses for separately identified sources.

**Interpretation for Athaar:** The license supports embedding selected classical tafsir resources in the app, subject to the exact resource being a classical work covered by this license and not carrying conflicting third-party material. It does not grant blanket rights to all material exposed by the API or included in the catalogue. Although attribution is not required for in-app use, Athaar should still show source, author, edition, Quranpedia version and applicable notices in its About/source screen.

### Third-party data that requires separate handling

The dump license explicitly identifies:
- **Quranic Arabic Corpus morphology v0.4:** GNU GPL; source and a link to Quranic Arabic Corpus must be identified. This is a separate license from Quranpedia's general dump license.
- **Quranic Treebank syntax data:** MIT; built on Quranic Arabic Corpus work. Keep its source/license record separate.

Do not treat the Quranpedia umbrella license as replacing these third-party obligations. The morphology corpus and its derived data need an independent compatibility review before being included in Athaar.

## 3. Candidate classical tafsir files

The official dump catalogue lists, among others:

| Catalogue entry | File | Compressed size shown | Assessment |
|---|---|---:|---|
| جامع البيان في تأويل آي القرآن | `tafsir-book-4.json.gz` | 9.6 MB | Classical-work candidate; verify exact book metadata and edition |
| معالم التنزيل | `tafsir-book-2.json.gz` | 4.3 MB | Classical-work candidate; verify exact book metadata and edition |
| تفسير الجلالين | `tafsir-book-272.json.gz` | 838 KB | Classical-work candidate; verify exact book metadata and edition |
| تفسير القرآن العظيم | `tafsir-book-136.json.gz` | 7.9 MB | Candidate only; verify author/edition from the authoritative book record before selection |

The catalogue's file name and display title are not sufficient for final approval. Before selecting any book, fetch its official `/v1/book/{book_id}` record and record:
- stable book ID, exact title and type;
- author and any editor, verifier, introducer, reviewer or translator;
- edition, publisher, publication year and any attached source references;
- the book's current presence in the catalogue and absence from the withdrawn-book list;
- exact file SHA-256 from the current manifest and the dump version;
- confirmation that the file contains only the covered classical text and permitted digitization/metadata, not a restricted modern edition or unrelated copyrighted additions.

The API documentation exposes these metadata fields from `GET /v1/book/{book_id}`. Do not infer author/editor/edition details from a file name alone.

## 4. Arabic word meanings: useful lead, but not yet a complete word-by-word source

The dump catalogue lists `meanings.json.gz` as **غريب القرآن — معاني كلمات كل آية** (731 KB). This is a promising lead for explaining difficult or uncommon Quranic vocabulary.

However, the public API documentation describes the ayah options and book-content model; it does not establish that this file provides a complete, independently aligned lexical gloss for every token in all 6,236 ayahs. A label that says “meanings of words in each ayah” is not proof of a complete word-by-word dictionary.

Before using it for Athaar's word-tap feature, inspect the schema and representative records and establish:
1. whether each meaning points to an exact word/token or only to an ayah/book;
2. whether the underlying work is a named classical `غريب القرآن` book with author and source metadata;
3. whether all relevant occurrences are covered, including repeated forms and clitics;
4. whether the exact word span maps to Athaar's canonical Tanzil Uthmani word coordinates without text alteration;
5. whether the displayed explanation is actually a lexical meaning and not a full-ayah commentary paragraph.

**Current decision:** do not present this file as complete Arabic word-by-word meanings yet. It may become a curated “غريب القرآن / meanings of uncommon words” layer after schema inspection, source attribution and qualified Arabic/Quran review. Do not invent missing meanings.

The separate `morphology.json.gz` is not a substitute for Arabic definitions: morphology describes grammatical properties, segmentation and roots. It also carries the separately identified Quranic Arabic Corpus GPL obligations.

## 5. Translations and contemporary works

Quranpedia's own license explicitly says translations and contemporary works remain the intellectual property of their authors and publishers. Therefore:
- The Quranpedia dump license alone does not authorize bundling every translation book.
- Approve each exact translation edition only after recording its author/translator, publisher, edition, rights statement and offline redistribution permission.
- Do not bundle a translation merely because it appears in `/translation-books`, `translations.json.gz`, an official dump, or a third-party repository.
- Public-domain status must be checked for the exact edition and jurisdiction; an old underlying work does not automatically clear a modern translation, editorial revision or publisher's edition.

The API supports live translation access, but live API availability is a distinct delivery class from local redistribution.

## 6. Withdrawal, versioning and update obligations

The official dump page records that **34 withdrawn book IDs (the source describes the event as 33 book removals) were removed on 2026-11-30 for copyright reasons** and explicitly instructs consumers to delete those books from any retained dump/API copy and stop distributing them. The exact withdrawn IDs are recorded on the official page and must be copied into an automated exclusion check when building any content pack.

Required controls:
- Pin the exact dump version and per-file SHA-256 in Athaar's content manifest.
- Obtain files only from `api.quranpedia.net` official dump URLs.
- Never build from third-party mirrors or from bulk crawling of live API endpoints.
- On reconnect/update, consult the official `/v1/changes?since=<version>` delta feed; apply additions/corrections and immediately remove withdrawn resources.
- Make delta application transactional and idempotent; preserve user reading progress and notes.
- If a new release contains a removed book, fail the pack validation and prevent its inclusion.
- Keep the bundled content usable offline even when the update check cannot connect; never make startup dependent on a delta request.

The API policy expressly discourages scraping/mirroring the live API and points developers to official versioned dumps for dataset use. Use the official dump and change feed, not thousands of live requests to construct a local mirror.

## 7. Recommendation for Athaar

**Recommended next engineering step (not implemented in this dossier):**
1. Obtain only the current manifest and metadata for a small shortlist of classical Arabic tafsir candidates.
2. Verify each `/v1/book/{id}` record, author/editor/edition fields, per-file SHA-256 and withdrawn status.
3. Inspect a small sample of ayah records against the source work and conduct qualified scholarly review.
4. Prototype one selected small classical tafsir as a private local content pack; measure compressed and expanded size, import time, Drift query performance and offline first-launch behavior.
5. Separately inspect the `meanings.json.gz` schema and candidate `غريب القرآن` book records before deciding whether the feature should be called “غريب القرآن” rather than “معاني كل كلمة”.
6. Keep translations, contemporary works, QAC morphology and syntax under separate rights records.

**No Quranpedia content payload is approved for immediate bundling by this dossier.** The general terms establish a promising app-use pathway for classical tafsir, but exact book metadata, file integrity, source review and content accuracy must be completed for each chosen resource.

## 8. Sources consulted (reviewed 2026-12-02)

1. Quranpedia official versioned dump catalogue, version 2026-11-30: https://api.quranpedia.net/dumps?lang=en
2. Quranpedia data license, version 2026-11-30: https://api.quranpedia.net/dumps/LICENSE.md
3. Quranpedia API documentation, including usage policy, ayah options, book-content and book-metadata endpoints: https://api.quranpedia.net/
4. Quranpedia changes endpoint documentation linked from the API docs: https://api.quranpedia.net/ (Changes / delta sync section)

**Limitations:** The gzip content files were not downloaded or inspected for this review. No content schema, exact book metadata, complete word alignment or text accuracy claim is made. The dossier is a source-rights and feasibility review, not a scholarly endorsement or legal opinion.


## 9. Compact default tafsir strategy for Athaar

The product requirement is **one compact tafsir that provides a useful default explanation across the Qur'an**, with additional tafsir books offered as optional user-initiated downloads. Athaar should not bundle the 147-book catalogue or the 897.7 MB aggregate archive.

### Recommended candidate: Tafsir al-Jalalayn

The current official dump catalogue lists:
- Book ID: `272`
- File: `tafsir-book-272.json.gz`
- Compressed size: **838 KB**
- Catalogue description: one per-book file containing that book's content for Quran ayahs.
- Quranpedia's book record describes Tafsir al-Jalalayn as concise and brief in expression, and records the authors as Jalal al-Din al-Mahalli and Jalal al-Din al-Suyuti. The record displays Dar al-Hadith, Cairo, first edition, 1422 AH / 2001 CE.

This is the most suitable **current technical candidate** for the small preinstalled baseline: the underlying work is classical, its style is explicitly described as concise, and the official Quranpedia dataset license permits in-app use of the classical tafsir data. It is smaller than the alternative full-corpus candidates listed below.

### Important comparison and rights boundary

| Candidate | Official compressed size | Current decision |
|---|---:|---|
| Tafsir al-Jalalayn, book 272 | 838 KB | Preferred compact bundled candidate, subject to edition/source and coverage validation |
| Al-Tafsir al-Muyassar, book 2012 | 616 KB | Do not assume the classical-works permission covers it; the book record identifies King Fahd Complex as author/rightsholder. Obtain an explicit resource-level permission/terms decision |
| Al-Mukhtasar fi Tafsir al-Quran, book 2003 | 581 KB | Smaller, but book record identifies Tafsir Center for Quranic Studies as author and publisher; obtain explicit resource-level permission before bundling |
| Al-Muntakhab fi Tafsir al-Quran, book 10 | 595 KB | Contemporary multi-author/publisher record; do not treat as cleared by the classical-works license |

The fact that a candidate is smaller does not make it the better licensed choice. For now, use book 272 as the preferred rights-compatible candidate, not as a final content approval.

### Required checks before it becomes the bundled default

1. Obtain the exact `tafsir-book-272.json.gz` file from the official versioned dump and verify its SHA-256 against that version's manifest.
2. Inspect its actual records and confirm coverage of the canonical Quran reference: every expected surah/ayah key must be present and unique, with no incorrect coordinate joins. Record missing/empty interpretation entries separately; do not silently claim full per-ayah coverage if any are absent.
3. Compare a representative sample (beginning, middle and end of surahs, long/short passages, and known edge cases) against the Quranpedia text view and the named edition.
4. Resolve the precise status of the 2001 Dar al-Hadith edition's editorial contribution. The Quranpedia data license covers classical tafsir works and Quranpedia's digitization/verification, but the book record identifies a modern publisher/edition; obtain written clarification from Quranpedia if the bundled file contains protected modern editorial matter beyond the classical source text.
5. Have qualified reviewers check a representative sample for text accuracy and explanatory suitability before marking it reviewed.
6. Bundle only after all checks pass. Keep the source/version/author/edition and any applicable notice in Athaar's About / Sources view.

**Important:** The web documentation provides the catalogue size and states the per-book dump format covers Quran ayahs, but the gzip payload was not inspected in this review. This dossier does not claim that all 6,236 ayahs already have a non-empty al-Jalalayn record.

### Delivery model for all other tafsir editions

- The app installer contains only the one approved compact default tafsir.
- Additional editions appear in an in-app “Download tafsir” catalogue, with name, author, language, edition, compressed/estimated download size, source, licence, and device-storage estimate.
- A user starts each download explicitly. The app downloads only the selected resource from an approved source, verifies checksum/version, imports it atomically, and makes it available offline.
- Provide pause/retry, progress, deletion per edition, and a clear “available offline” state. Deleting a downloaded tafsir must not delete notes, bookmarks, or reading progress.
- Do not expose a download action for blocked, withdrawn, or rights-unclear books. A book being present in the public catalogue is not sufficient approval.
- If a resource is online-only under its exact terms, show it as online-only rather than offering an offline download.
- Keep the core Quran reader and default tafsir available without network regardless of the download catalogue or update service.

The 147-book / 897.7 MB library is an optional catalogue, not part of the Athaar installer. Each book must be individually approved before it can be offered as a downloadable offline pack.



## 9. Follow-up: choose one compact default, not a large tafsir library (2026-12-02)

The product owner clarified the requirement: one concise default tafsir included with Athaar, with all additional editions offered as optional downloads. The 147-book/897.7 MB catalogue must not be bundled.

Two specific candidates were inspected further:

### Al-Tafsir al-Muyassar — book 2012

- Official dump file: `tafsir-book-2012.json.gz`, **616 KB compressed**.
- The official book record names King Fahd Complex as the author/rightsholder.
- The official index lists all **114 surahs**.
- Its Al-Fatiha page shows an interpretation for all seven verses, including the basmala (1:1), and says all Al-Fatiha ayahs have been displayed.
- **Rights status for Athaar offline bundling: BLOCKED pending explicit permission.** Quranpedia's license says contemporary works remain their authors'/publishers' intellectual property. The reviewed official King Fahd Complex pages did not provide an explicit right to redistribute this exact Al-Muyassar edition inside Athaar's offline app package. A third-party application's claim that it has written permission is not permission for Athaar.

### Tafsir al-Jalalayn — book 272

- Official dump file: `tafsir-book-272.json.gz`, **838 KB compressed**.
- The work is a concise classical tafsir by al-Mahalli and al-Suyuti; the catalogue record identifies the Dar al-Hadith, Cairo, first edition (1422 AH / 2001 CE).
- Quranpedia's classical-works clause is a possible basis for in-app use, subject to the exact dump and edition boundary.
- The official Quranpedia page for Al-Fatiha 1:1 explicitly states: `لا يوجد تفسير لهذه الآية في هذا الكتاب.`
- It is therefore not accurate to claim that this work offers non-empty commentary for every ayah. The app must preserve explicit missing-entry states rather than fabricate or substitute text.

### Updated recommendation

Al-Muyassar is the preferred content/product candidate **if** the rightsholder grants written permission for app packaging and offline storage. Jalalayn is a possible classical fallback only if its exact dump is inspected and every missing coordinate is reported clearly. Neither resource's exact gzip payload was retrieved in this execution session, so no SHA-256, schema, record count, or complete 6,236-ayah coverage is asserted.

Detailed rights/coverage review: `docs/content-reviews/default-tafsir-rights-and-coverage.md` (issue #61).

Official evidence:
- Al-Muyassar book: https://quranpedia.net/book/2012
- Al-Muyassar 114-surah index: https://quranpedia.net/tafsirs/2012
- Al-Muyassar Al-Fatiha page: https://quranpedia.net/surah/1/1/book/2012
- Jalalayn book: https://quranpedia.net/book/272
- Jalalayn Al-Fatiha 1:1 page: https://quranpedia.net/surah/1/1/book/272
- Quranpedia data licence: https://api.quranpedia.net/dumps/LICENSE.md

The optional download catalogue remains gated per book: only individually rights-approved resources may be offered, and each install must verify version/hash, install atomically, work offline after install, support deletion, and obey Quranpedia withdrawal updates.
