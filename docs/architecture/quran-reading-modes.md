# Quran reading modes in Athaar

## Supported v1 modes

Athaar provides two presentation modes over the same licensed, locally stored Tanzil Uthmani v1.1 content:

- **Reference mode — Hafs:** the Amiri Quran reflowable page-group reader. Its 604 Tanzil page numbers are logical navigation groups, not a claim of printed Mushaf line-layout fidelity.
- **Downloaded text mode:** a standalone, interactive surah/ayah reader backed directly by the imported Drift Quran tables. It works without a network connection after the licensed dataset is present.

Both modes represent the same Hafs reading; downloaded text is not a separate riwayah or translation.

## Mode restoration and navigation

- The single Drift `reading_positions` row stores the current surah, ayah, and `readingMode` (`hafs_mushaf` or `downloaded_text`).
- Opening `/quran` restores the saved mode and coordinate.
- Hafs -> downloaded text preserves the selected ayah, or the first ayah in the current logical page group when no ayah is selected.
- Downloaded text -> Hafs preserves the selected ayah and maps it through the existing Tanzil adapter.
- Surah selection and ayah selection in downloaded text update the local reading position immediately.
- Text font size and the reader's independent night-mode preference are stored in Drift app metadata.

## Offline and content-integrity boundaries

The downloaded-text reader queries `quran_surahs` and `quran_ayahs` in the local Drift database. It does not fetch Quran text from a network service. The bundled/imported Tanzil Uthmani v1.1 payload remains the canonical text source.

No reader interaction rewrites source text, tashkeel, ayah numbering, surah/ayah identifiers, juz metadata, or page metadata. The basmala display helper is presentation-only and does not mutate canonical rows.

## Licensing and typography

- Quran text: Tanzil Uthmani v1.1, subject to the source's attribution and redistribution terms recorded in the imported manifest.
- Quran font: Amiri Quran Regular 1.003, SIL Open Font License 1.1.
- QCF assets and King Fahd-specific source materials are outside the v1 implementation.
