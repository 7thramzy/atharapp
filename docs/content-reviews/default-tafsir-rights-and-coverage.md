# Compact Default Tafsir — Rights and Coverage Decision

**Review date:** 2026-12-02  
**GitHub issue:** #61  
**Owner requirement:** One compact Arabic tafsir with the application, with individually rights-cleared additional tafsirs offered as optional downloads.  
**Decision:** **No default tafsir payload is approved for the installer yet.** Al-Tafsir al-Muyassar (book 2012) is the smallest product-fit candidate but is blocked pending explicit King Fahd Complex authorization for offline app distribution. Ma'alim al-Tanzil / al-Baghawi (book 2, 4.3 MB) is the strongest classical-coverage candidate found so far: Quranpedia lists 114 surahs and shows Al-Fatiha commentary beginning with the basmala, but the exact Dar Taiba fourth-edition/editorial rights need review. Tafsir al-Jalalayn (book 272) is concise but has no separate commentary at Al-Fatiha 1:1. All exact payload hashes, 6,236-coordinate coverage and edition rights remain to be verified.**  
**Scope:** Source/rights and coverage review. No tafsir payload was downloaded, copied, or committed.

## 1. Product packaging decision

Athaar should not bundle the full Quranpedia tafsir catalogue. The intended first-release shape is:

1. One compact, approved Arabic default tafsir in the installer.
2. A separate optional catalogue where a user can choose additional approved tafsirs to download.
3. All installed tafsir packs remain available offline after installation.
4. Online catalogues and update checks must never block Quran reading or the default offline tafsir.
5. Never expose a download control for an unapproved, withdrawn, or rights-unclear edition.

The Quranpedia catalogue currently lists 147 tafsir files totalling 897.7 MB. This is a catalogue for user choice, not an app-install payload.

## 2. Candidate A — Al-Tafsir al-Muyassar (preferred product fit, rights blocked)

**Quranpedia book ID:** 2012  
**Official dump file:** `tafsir-book-2012.json.gz`  
**Compressed size shown:** 616 KB  
**Rights holder identified by Quranpedia:** King Fahd Complex for the Printing of the Holy Quran  
**Language:** Arabic

### Coverage evidence actually checked

- Quranpedia's book record identifies the King Fahd Complex as the author/rightsholder for book 2012.
- Quranpedia's tafsir index at `/tafsirs/2012` lists **all 114 surahs**.
- The official Al-Fatiha page displays the interpretation for all seven Al-Fatiha ayahs, including the basmala at ayah 1.
- The page reports that all ayahs for Al-Fatiha have been displayed.

This is a materially better fit than Jalalayn for a compact first-use explanation, especially because the first verse/basmala is explained in the displayed Al-Fatiha sample.

### Rights decision

Quranpedia's official data license version 2026-11-30 says:
- classical tafsir works are shared heritage;
- translations and contemporary works remain the intellectual property of their authors and publishers;
- use inside an app is free only within the scope of the licensed data;
- the license does not establish that a third-party rightsholder has waived rights over a modern work.

The book record names the King Fahd Complex, so the general classical-tafsir permission is not sufficient to clear Al-Muyassar. The official Complex website describes its mission and digital Qur'an services, but the pages reviewed for this dossier did **not** provide an explicit permission that clearly covers embedding this exact Al-Muyassar edition in Athaar and distributing it offline inside an app package.

A third-party app's statement that it has written permission is not a permission granted to Athaar.

**Decision:** preferred technical/content candidate, but BLOCKED for bundling and user-downloaded offline redistribution until Athaar receives a written permission or an official published licence that expressly covers:
- the exact Al-Muyassar edition and its content file;
- in-app display and storage;
- distribution inside Android, Windows, and iOS app packages;
- user-initiated offline downloads, if the same permission covers them;
- attribution, notice, modification, commercial/non-commercial, and update conditions.

## 3. Candidate B — Tafsir al-Jalalayn (classical-rights fallback)

**Quranpedia book ID:** 272  
**Official dump file:** `tafsir-book-272.json.gz`  
**Compressed size shown:** 838 KB  
**Edition shown:** Dar al-Hadith, Cairo; first edition; 1422 AH / 2001 CE  
**Authors:** Jalal al-Din al-Mahalli and Jalal al-Din al-Suyuti

Quranpedia describes the work as concise and brief in expression. It is a classical tafsir and is therefore within the classical-works category covered by Quranpedia's official 2026-11-30 data licence for in-app use, subject to confirming that the selected dump contains no separately protected modern editorial additions beyond the licensed digitization/metadata.

### Coverage defect observed

The official Quranpedia page for Al-Fatiha 1:1, book 272, explicitly displays:

> لا يوجد تفسير لهذه الآية في هذا الكتاب.

Therefore, it is incorrect to describe this exact edition as providing a non-empty interpretation for every ayah. It may still span all 114 surahs and be useful as a default, but the app must preserve the distinction between:
- an ayah with an explanation;
- an ayah covered by a range-level explanation;
- an ayah for which the book contains no separate explanation.

Do not fabricate a missing explanation or silently copy a different tafsir under the Jalalayn label.

**Decision:** legitimate fallback candidate for an intentionally concise classical baseline, but not yet accepted as the single complete first-release default. The exact dump must be inspected to enumerate all uncovered references and confirm file provenance.

## 4. Comparative decision

| Criterion | Al-Muyassar (2012) | Al-Jalalayn (272) |
|---|---|---|
| Quranpedia compressed size | 616 KB | 838 KB |
| Product style | Modern concise explanation | Classical, very concise |
| Surah coverage evidence | Official index lists 114 surahs | Described as a complete classical tafsir work |
| Al-Fatiha 1:1 | Explanation is displayed | Quranpedia says no tafsir exists for this ayah |
| License status for Athaar offline bundle | **BLOCKED — rightsholder permission needed** | Conditional candidate under classical-work clause |
| Current selection | Preferred if permission is granted | Fallback only, with explicit missing-entry handling |

**Recommended path:** seek permission for Al-Muyassar first because it better matches the intended concise, accessible default and has a demonstrated explanation for the basmala in the reviewed Al-Fatiha sample. If the rightsholder does not authorize offline app distribution, decide whether Jalalayn's known gaps are acceptable for the baseline; do not silently substitute the latter or claim every ayah has commentary.

## 5. Exact content verification required before bundling either candidate

The .json.gz files could not be fetched in this execution environment, so no checksum, schema, record count, or complete coverage claim is made.

For the exact pinned version, a controlled content-preparation task must:

1. Obtain the official Quranpedia manifest and exact book file only from `api.quranpedia.net/dumps`.
2. Record dump version, `license.version`, `built_at`, official download URL, compressed and expanded byte counts, and SHA-256.
3. Confirm that the book ID in the file matches the selected metadata record.
4. Validate the expected Quran coordinate universe using the canonical Athaar Hafs ayah counts (114 surahs / 6,236 ayahs).
5. Expand range-based `ayahs` references into individual coverage coordinates without altering the source text.
6. Detect duplicate, overlapping, missing, invalid, and out-of-range references.
7. Report exact missing coordinates separately from covered coordinates; no missing content may be synthesized.
8. Compare representative text samples with the official book pages and the identified edition.
9. Keep the source text unchanged, including Arabic orthography and punctuation; any display-only transformation must not mutate the stored source.
10. Check the official `removed_books` manifest and the `/v1/changes` removal list before every pack release.

The current dump page says each tafsir file is the per-book content for all Quran ayahs in the same schema as `/v1/ayah/{s}/{a}/book/{id}`. The API response can contain a book plus content segments whose `ayahs` field is a verse or verse range. The validator must respect those ranges rather than assuming one row equals one ayah.

## 6. Optional tafsir downloads

Additional editions remain optional and are not part of the app installer.

Each candidate must have an explicit resource-level rights record before appearing in the public download catalogue. For a permitted edition:

- Show title, author/rightsholder, edition, language, version, licence, download size, and source.
- Download only the official versioned file, not by requesting thousands of live per-ayah API endpoints.
- Verify SHA-256 and version before exposing the pack to the reader.
- Import/install atomically; an interrupted or corrupt file must never appear as installed.
- Support retry, resume where safely supported, storage reporting, and deletion by edition.
- Deleting an optional tafsir must not delete Quran text, notes, bookmarks, or reading/memorization progress.
- Preserve the source's original text unchanged.
- On update, consume the official changes feed and remove withdrawn resources as required. Updating must never block offline startup.
- Keep every already-installed lawful pack available offline if an update check cannot connect.

## 7. Current implementation blocker

The repository currently displays Al-Jami' Al-Wajiz through a pinned online endpoint. It does not yet contain a licensed, verified, locally bundled Al-Muyassar or Jalalayn payload, a verified content manifest, or a complete offline pack installation/query path for Quranpedia tafsir records.

The official gzip download could not be retrieved by the current execution environment (the browser could identify the official link but could not return `application/gzip`; container network DNS resolution also failed). The app's database schema and Quran study screen also have active owners/overlapping PR work, so this review did not edit those paths or improvise a schema.

**Do not mark offline default tafsir complete until the rightsholder and payload validation gates above are closed.**

## 8. Sources reviewed on 2026-12-02

- Quranpedia official versioned dump catalogue (2026-11-30), including book 272 (838 KB) and book 2012 (616 KB): https://api.quranpedia.net/dumps
- Quranpedia data licence (2026-11-30): https://api.quranpedia.net/dumps/LICENSE.md
- Quranpedia API book metadata and content schema: https://api.quranpedia.net/
- Tafsir al-Jalalayn book record: https://quranpedia.net/book/272
- Tafsir al-Jalalayn Al-Fatiha 1:1 page (explicit no-tafsir message): https://quranpedia.net/surah/1/1/book/272
- Al-Muyassar book record: https://quranpedia.net/book/2012
- Al-Muyassar surah index (114 surahs): https://quranpedia.net/tafsirs/2012
- Al-Muyassar Al-Fatiha page (all seven ayahs displayed, including basmala): https://quranpedia.net/surah/1/1/book/2012
- King Fahd Complex official website and digital services: https://qurancomplex.gov.sa/
- A third-party app's rights statement was observed but is not treated as permission for Athaar: https://qarrirapp.com/en/sources

**Limitations:** The exact gzip payload was not inspected. Full 6,236-ayah coverage is therefore not proven for either candidate. No written permission from King Fahd Complex was obtained in this review.


## 4. Candidate C — Ma'alim al-Tanzil (al-Baghawi): broader compact fallback

**Quranpedia book ID:** 2  
**Official dump file:** `tafsir-book-2.json.gz`  
**Compressed size shown:** 4.3 MB in the current official dump catalogue  
**Author:** Abu Muhammad al-Husayn ibn Mas'ud al-Baghawi (d. 516 AH)  
**Edition metadata shown by Quranpedia:** Dar Taiba for Publishing and Distribution; fourth edition; eight volumes; edited/annotated by Muhammad Abdullah al-Nimr, Uthman Jum'ah Damiriyah, and Sulayman Muslim al-Harsh.

### Coverage and style evidence

- Quranpedia's book index at `/tafsirs/2` lists **114 surahs**.
- The official Al-Fatiha page for book 2 includes commentary beginning with the basmala and describes the seven verses.
- Quranpedia describes the work as **متوسط** (medium/moderate in scope), and says it draws on reports from the Companions, Successors and later scholars.
- This makes it a plausible more complete default than Jalalayn, whose Al-Fatiha 1:1 page explicitly has no separate commentary. It is also still small as a compressed app content pack at 4.3 MB, though larger than the sub-1MB candidates.

### Rights boundary

The underlying Baghawi work is classical, so it is a candidate for Quranpedia's classical-works provision. However, the book record identifies a modern publisher, a fourth edition, and three modern editors/annotators. The exact gzip file was not inspected, and the public-facing data licence does not automatically prove that every modern editorial addition in that edition may be redistributed inside Athaar.

**Decision:** a strong candidate for the *content/coverage* requirement, but still **CONDITIONAL / RIGHTS REVIEW REQUIRED** for this exact published edition. Before bundling, verify whether the file contains only the classical underlying text plus Quranpedia's permitted digitization/verification, or also protected modern editorial contributions. Obtain clarification from Quranpedia and/or Dar Taiba if the latter content is included.

### Updated comparison

| Candidate | Compressed size | Surah index | Fatiha 1:1 | Current rights state |
|---|---:|---|---|---|
| Al-Muyassar (2012) | 616 KB | 114 surahs | Commentary present | Blocked pending King Fahd Complex authorization |
| Ma'alim al-Tanzil / al-Baghawi (2) | 4.3 MB | 114 surahs | Commentary begins with basmala | Classical-work candidate; modern edition/editorial rights need verification |
| Jalalayn (272) | 838 KB | 114-surah catalogue candidate | Explicitly no separate commentary | Conditional classical candidate with known gap |

**Recommended next check:** prioritize a rights clarification for book 2 as the compact-classical fallback while also pursuing the smaller Al-Muyassar permission request. The file remains unapproved for bundling until its exact SHA-256, 6,236-reference coverage, edition provenance and rights are verified.

Official pages:
- Dump catalogue (book 2, 4.3 MB): https://api.quranpedia.net/dumps?lang=en
- Book record: https://quranpedia.net/book/2
- 114-surah index: https://quranpedia.net/tafsirs/2
- Al-Fatiha commentary: https://quranpedia.net/surah/1/1/book/2

