# Handoff: QCF Hafs page-map integrity test

**Branch:** `agent/quran/qcf-page-map-integrity-main`
**Scope:** Automated integrity validation for the 604-page QCF Hafs page map.

## Test contract

- Loads the canonical Tanzil Uthmani v1.1 asset from the test bundle.
- Verifies the canonical source has 114 surahs and 6,236 ayahs.
- Traverses QCF pages 1–604 and requires every page to contain at least one section.
- Validates each section's surah and ayah range, including non-reversed ranges.
- Confirms the QCF sequence matches canonical surah/ayah order and covers each ayah exactly once, with no duplicate coordinates, gaps, or empty canonical text.
- Confirms the complete traversal begins at 1:1 and ends at 114:6.

## Boundaries

- QCF printed page breaks are not asserted to match another edition's page breaks; the QCF renderer owns its own map.
- This automated check proves coordinate coverage/order only. It does not prove visual glyph shaping, RTL layout, page rendering, or rights to redistribute embedded QCF fonts/page assets.
- Physical-device visual review and exact asset-rights approval remain separate release gates.

## Revalidation

This test was ported onto current main. The initial CI run began before PR #80's audio integration was merged; rerun the full PR workflow on the latest branch head before merging.
