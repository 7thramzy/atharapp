# Athaar font assets

Athaar now bundles two fonts so core Arabic typography remains available without network access.

## Cairo — application interface

- File: `Cairo-Variable.ttf`
- Family: Cairo, variable weight/slant
- Version: 3.130
- Designer: Mohamed Gaber / The Cairo Project Authors
- Source: https://github.com/google/fonts/tree/main/ofl/cairo
- Upstream source commit recorded by Google Fonts: `73d16933c6a0f341c27a69e401da83dcb0d53114`
- License: SIL Open Font License 1.1; full notice: [OFL-Cairo.txt](OFL-Cairo.txt)
- Git object SHA-1 for the exact committed binary: `25641b1c828857698457bcd9f5a102616b4e8033`

Cairo is the global UI font. It is not the canonical Quran/Mushaf font.

## Amiri — Arabic reading-text fallback

- File: `Amiri-Regular.ttf`
- Family: Amiri, Naskh
- Version: 1.002
- Designer: Khaled Hosny and the Amiri Project Authors
- Source: https://github.com/google/fonts/tree/main/ofl/amiri
- Upstream source commit recorded by Google Fonts: `04d40ee68cc6b8cb6870eca81a8a7451165aa95a`
- License: SIL Open Font License 1.1; full notice: [OFL-Amiri.txt](OFL-Amiri.txt)
- Git object SHA-1 for the exact committed binary: `14dfa0d6c80db50460d23daa306a7ac92e74676f`

Amiri is used for the plain-text Quran reading view only. It does not replace QCF page-font assets or claim to reproduce the official Madinah Mushaf page layout.

## Offline and licensing requirements

- Both font files are bundled in the application; no runtime font download is required.
- Preserve the complete OFL notices with every distributed build.
- The fonts may be bundled with Athaar but must not be sold by themselves.
- Quran text remains the unchanged canonical Tanzil text; font rendering must never modify it.
- Device rendering and shaping still require Android/iOS visual QA.
