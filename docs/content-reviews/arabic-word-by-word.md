# Arabic word-by-word meanings and morphology — source and rights review

**Review date:** 2026-12-01  
**GitHub issue:** #34  
**Decision:** **BLOCKED for an Arabic lexical-meaning layer; CONDITIONAL research candidate for a separate morphology layer.**  
**Scope:** Resource identification, linguistic scope, licensing, attribution, offline use, and alignment feasibility. No religious text, translation, morphology data, or binary asset is copied into this repository by this review.

## 1. Executive decision

Athaar does not yet have a verified, licensed edition that provides a short Arabic lexical meaning for each canonical Quranic word and permits the intended use in an offline-first application.

The sources reviewed provide distinct kinds of information that must not be conflated:

- Quran Foundation (QF) publishes word-by-word translations in several non-Arabic languages and a separate transliteration resource. Its current documented language list does not include Arabic.
- Quranic Arabic Corpus (QAC) provides word-level morphology, grammatical features, syntactic analysis and an English contextual gloss. That is not an Arabic lexical dictionary or a reviewed Arabic explanation for every Quranic word.
- Greentech Apps Foundation (GTAF) advertises Arabic word meaning, Arabic i'rab, roots and grammar in its own application, but its public description of word-by-word translations lists non-Arabic languages. The public pages reviewed do not grant Athaar a resource-level right to copy and redistribute the Arabic meanings or underlying files.
- Public GitHub datasets that combine QAC, QF, QUL or GTAF sources are not automatically licensed as a single reusable dataset. A repository-level MIT/GPL licence cannot override source-specific restrictions.

**Go/no-go:** Do not add Arabic lexical meanings to the production app, bundle a third-party word-meaning file, or manufacture missing glosses with AI. The feature remains blocked until an exact edition, rights holder, redistribution/offline permission, attribution and word-coordinate mapping are documented and independently reviewed.

## 2. Candidate review

| Candidate | What it actually provides | Rights / distribution finding | Decision |
|---|---|---|---|
| Quran Foundation Content API — word-by-word translations | Per-word translations in supported languages; each resource is one language. Current published list: sq, bn, zh, dv, en, fr, hi, id, inh, fa, sd, ta, tr and ur. Arabic (ar) is not listed. | QF content may be displayed in an end-user application under its Developer Terms. It must not be redistributed as a dataset/package. If a resource is available through Content Sync, that is the only permitted way to maintain an offline copy; sync at least every 7 days whenever connectivity permits. Credit QF and the named edition. QF content must not be used for AI/ML training, fine-tuning or evaluation. | **Not a source for Arabic lexical meanings.** Possible future source for separately selected non-Arabic word translations only, after QF access and sync requirements are implemented. |
| Quran Foundation quran_core:1 | Canonical Quran verse text and word records/scripts (Uthmani, Imla'i, IndoPak, Tajweed, etc.), plus navigation metadata. | Subject to QF Developer Terms and the Content Sync lifecycle. | **Not a lexical-meaning dataset.** Word segmentation/text must not be relabelled as word meanings. |
| Quranic Arabic Corpus v0.4 | Arabic word morphology, POS, syntactic features, i'rab/treebank analysis, roots/lemmas and contextual English glosses. | Download terms require verbatim copies; changing the annotation file is not allowed. Its FAQ describes the intended corpus as freely available for non-commercial use under GPL and says annotations/word-by-word translation are still subject to review. Preserve the complete notice and attribution/link. Commercial reuse is not cleared by this review. | **Conditional candidate for a separate morphology research layer**, subject to a project-specific licence compatibility decision, exact-file review and unchanged-file handling. **Not Arabic lexical meanings.** |
| Greentech Apps Foundation (GTAF) | Public product description advertises Arabic word meaning, Arabic E3rab and root/lemma/grammar detail inside its own app. Its published language list for word-by-word translations is Bangla, English, German, Hindi, Indonesian, Ingush, Malay, Russian, Tamil, Turkish and Urdu. | The public product/support pages reviewed do not identify a separate Arabic word-meaning dataset licence or grant Athaar permission to export, bundle, cache or redistribute the underlying content. Use inside GTAF's own app does not grant a third party reuse rights. | **Permission required.** Contact GTAF for the exact Arabic lexicon edition, authorship, data format, licence and written permission. No copying before approval. |
| Public combined datasets / GitHub repositories | Some projects combine Arabic word text, English or other-language glosses, morphology, roots, transliteration and full-ayah context. | Each component retains its own provenance and licence. One repository's MIT or GPL file does not prove that every third-party translation, gloss, morphological annotation or Quran text inside it can be reused. | **Not approved as a data source** unless every included field is mapped to its original resource and its rights are verified separately. |
| Classical Arabic lexicons (for example, Mufradat Alfaz al-Qur'an, Maqayis al-Lugha, Lisan al-Arab) | Potentially useful lexical definitions and semantic roots, but not automatically a prepared, aligned per-word Quran dataset. | The old underlying work and a modern edition/digital transcription are separate rights questions. A modern editor, publisher, database, digitization, typography or annotation layer may carry rights even when the classical text itself is old. No exact edition or digitization grant was cleared in this review. | **Research candidate only.** Select an exact edition and establish rights to the digitized text before any extraction or bundling. |

## 3. Quran Foundation — exact resource boundary

Official documentation:
- Word-by-word translation resource group: https://api-docs.quran.foundation/docs/content_apis_versioned/4.0.0/word-by-word-translations/
- Current FAQ and language list: https://api-docs.quran.foundation/docs/tutorials/faq/
- Content Sync guide: https://api-docs.quran.foundation/docs/tutorials/content-sync/getting-started/
- Developer Terms: https://api-docs.quran.foundation/legal/developer-terms/
- Word-level field reference: https://api-docs.quran.foundation/docs/api/field-reference/

The API documentation states that each word-by-word translation resource covers one language. Its current FAQ lists Albanian, Bengali, Chinese, Dhivehi, English, French, Hindi, Indonesian, Ingush, Malayalam, Persian, Sindhi, Tamil, Turkish and Urdu. Arabic is absent. Requests for unsupported languages return the English word-by-word translation; they do not produce an Arabic lexicon.

The API and Content Sync expose separate groups for word-by-word translations and word-by-word transliterations. quran_core:1 contains word records and text/script variants, not Arabic lexical definitions. This distinction matters: text_uthmani or a word record identifies the canonical token; it does not explain the token's lexical meaning.

QF's Developer Terms allow qualifying end-user display in an app, including a commercial/freemium application under the stated constraints. They do not permit separately distributing QF Content or raw API data as a dataset, content package, download or API. For resources available via Content Sync, Content Sync is the only route to obtain and maintain an offline copy; the application must sync at least every seven days when connectivity permits and apply updates. QF content must not be used to train, fine-tune, evaluate or otherwise develop AI/ML models. QF and the selected named edition must be credited.

**Implementation implication:** QF may be considered later for an explicitly selected supported translation language through the correct Content Sync lifecycle. It cannot currently satisfy the missing Arabic lexical-meaning requirement.

## 4. Quranic Arabic Corpus — morphology is not Arabic semantics

Official sources:
- Corpus documentation: https://corpus.quran.com/documentation/
- FAQ: https://corpus.quran.com/faq.jsp
- Download and exact v0.4 terms: https://corpus.quran.com/download/
- GNU licence text: https://corpus.quran.com/license.jsp

The corpus documents word-level morphology, part-of-speech, syntactic treebank and semantic ontology resources. Its word-by-word gloss is contextual English guidance; it is not a short Arabic dictionary definition for every word.

The download page identifies version 0.4, copyright 2011 Kais Dukes, GNU General Public License, and explicit data terms:
- Verbatim copies may be copied and distributed; changing the file is not allowed.
- The source must be identified as Quranic Arabic Corpus, with a link to corpus.quran.com.
- The copyright notice must accompany verbatim copies and be reproduced appropriately in works derived from or containing a substantial portion.

The FAQ says annotation review is still ongoing and describes the eventual goal as a highly accurate annotated Quran available freely for non-commercial use under the GNU licence. This creates an important commercial-use question for Athaar: the current source information does not give this review a sufficient basis to approve embedding QAC-derived annotations in a future monetized product.

**Implementation implication:** If Athaar later wants a morphology view, treat it as a separate content product with its own licence review. Preserve the exact original file/notice, do not edit or silently normalize the source annotations, and obtain clarification about commercial app distribution before implementation. Do not relabel the English gloss as Arabic meaning.

## 5. Greentech Apps Foundation — permission request required

Public product source:
- https://gtaf.org/apps/quran/
- Error-reporting/content support: https://gtaf.org/support/how-can-i-report-an-error-in-the-arabic-text-translation-or-word-by-word-meaning/

GTAF's product page describes a feature set that includes Arabic word meaning, Arabic E3rab, Asbab al-Nuzul, roots/lemmas, grammar and verb forms. In the same public description, however, the languages explicitly listed for word-by-word translations are Bangla, English, German, Hindi, Indonesian, Ingush, Malay, Russian, Tamil, Turkish and Urdu. These public claims demonstrate that the GTAF application contains Arabic learning features; they do not identify the exact source edition or grant Athaar permission to reuse the underlying Arabic lexical data.

Before treating GTAF as a candidate source, request written answers to:
1. What is the exact source lexicon/edition used for Arabic word meanings?
2. Who authored, edited and digitized the data? Is the data an original GTAF editorial work or derived from a named classical lexicon?
3. Is there a downloadable API/dataset intended for third-party applications?
4. What licence governs the Arabic meanings, morphology, roots, and any annotations separately?
5. Are offline app storage, redistribution in Android/iOS/Windows application packages, modification, commercial use, and attribution permitted?
6. Are there restrictions on using the data in AI-assisted features or model evaluation?
7. Can GTAF provide a stable version, complete attribution notice, changelog and checksum?

Until those answers are received and documented, do not scrape GTAF's app, copy its word meanings, or use extracted content from a public repository that has not established the same permission chain.

## 6. Data integrity and future integration contract

If an exact Arabic lexical edition is approved later, implement it as an explanatory layer separate from the canonical Quran text. It must never replace or alter Tanzil Uthmani text or the Quran word record.

Minimum record fields:
- stable source ID, resource title, author/editor, rights holder and exact edition/version;
- source URL, retrieval date, original file checksum and full licence/permission notice;
- surah number, ayah number, 1-based token position and exact canonical word coordinate;
- Arabic source token exactly as supplied by the canonical dataset (for matching only);
- Arabic lexical definition(s), kept exactly as published, with references to the cited lexicon entry;
- source-specific review status, reviewer and review date;
- separate morphology fields (root, lemma, POS, case/form, affixes) with a distinct source and review status;
- update and takedown policy.

Validation requirements:
1. Every word mapping must resolve to exactly one canonical (surah, ayah, position) record; ambiguous mappings show no gloss.
2. Never use a meaning from the preceding/following token to fill a missing entry.
3. Preserve multiple lexical senses separately and attach their citations; do not collapse context-dependent meanings into a single unsupported gloss.
4. Do not infer a hadith grade, tafsir statement, or religious ruling from morphological metadata.
5. Keep lexical meaning, morphology, full-ayah translation, transliteration and tafsir as distinct data types in the UI and database.
6. A qualified Arabic/Quran content reviewer must assess a representative set, especially particles, attached clitics, pronouns, ambiguous roots, proper names and words with several contextual senses.
7. The full content set must pass source checksums, alignment checks and licence checks before being marked available offline.

## 7. Open blockers and next action

- [ ] Identify an exact Arabic lexical edition and digitization source.
- [ ] Obtain written redistribution, offline storage, app-store packaging and commercial-use terms for the exact edition.
- [ ] Ask GTAF whether its Arabic word-meaning content is available to third-party developers under a defined licence.
- [ ] Confirm whether any QF resource catalogue change adds Arabic word-by-word translations; recheck the published API list before implementation.
- [ ] Decide separately whether QAC morphology can be used under its exact non-commercial/GPL and no-change conditions.
- [ ] Create a signed-off source manifest and alignment test fixture only after rights are cleared.

**Final status: BLOCKED — do not implement or bundle an Arabic word-by-word meaning dataset yet.** This is a content-rights and source-availability gate, not an engineering failure. An honest unavailable state is preferable to an invented or unlicensed religious explanation.

## 8. Sources and retrieval date

All public sources listed above were reviewed on **2026-12-01**. A future source release or changed terms requires a new review; this dossier is not blanket permission for later editions.
