# Quranpedia Tafsir Pack Validation Runbook

**Scope:** Optional, user-initiated Quranpedia tafsir packs for Athaar.  
**Important:** This runbook does not approve any book for distribution. A rights review must approve the exact book/edition and offline use before it appears in an app catalogue.

## 1. Current product boundary

- The Athaar installer must contain at most one compact, exact-rights-cleared default tafsir. The current candidates remain gated in issue #61:
  - Al-Tafsir al-Muyassar (Quranpedia book 2012): preferred product fit, but offline app distribution is blocked pending explicit permission from King Fahd Complex.
  - Tafsir al-Jalalayn (book 272): classical-work candidate, but Quranpedia's Al-Fatiha 1:1 page states no separate tafsir exists for that verse; full coverage is not established.
- All other individually approved editions are optional user-selected downloads.
- Do not put unreviewed or rights-unclear book descriptors in the app's download catalogue.
- The Quranpedia download catalogue is not a blanket content licence. Recheck its current license, per-book rightsholder/edition metadata, and withdrawals before each pack release.
- Quranpedia's 2026-11-30 withdrawn list is enforced in the pack store. Update the list from the official changes feed whenever the pinned dump version changes.

## 2. Strict offline pack validation

Use the official versioned per-book dump, not thousands of live per-ayah API requests.

First read the official `manifest.json` and copy the exact:
- dump version;
- book file download URL;
- SHA-256 of the compressed file;
- compressed byte count.

Then run:

```bash
python3 -m unittest discover -s tooling/content/tafsir -p 'test_*.py' -v

python3 tooling/content/tafsir/validate_quranpedia_tafsir.py \
  --file /path/to/tafsir-book-272.json.gz \
  --book-id 272 \
  --dump-version 2026-11-30 \
  --expected-sha256 <64-hex-sha-from-official-manifest>
```

The validator:
- checks the compressed SHA-256 before parsing;
- verifies gzip and UTF-8 JSON integrity;
- verifies `license.version` and book ID;
- expands `ayahs` single coordinates, comma lists and ranges;
- compares coverage with the canonical 114-surah / 6,236-ayah Hafs coordinate universe;
- reports missing, duplicate, invalid and empty-text references;
- exits non-zero unless every ayah has a non-empty explanation exactly once.

A successful technical report is not a rights approval or scholarly endorsement. Attach the report and source metadata to the resource review dossier.

## 3. App-private install service

`QuranpediaTafsirPackStore` lives in:

`lib/features/tafsir/data/quranpedia_tafsir_pack_store.dart`

The service accepts a `TafsirPackDescriptor` that includes the exact book, edition, pinned dump version, official download URI, SHA-256, exact compressed byte count, and rights approval state.

It will:
1. reject descriptors not explicitly marked approved;
2. reject withdrawn Quranpedia book IDs;
3. accept HTTPS only from the official `api.quranpedia.net` host;
4. require the exact byte count and SHA-256;
5. resume only when a partial-file sidecar matches the exact book, version, URL, byte count and SHA-256; validate HTTP `Content-Range` before appending;
6. support cooperative cancellation while retaining partial bytes for retry;
7. decode gzip and validate the Quranpedia `book.id`, `license.version`, non-empty content segments, and ayah references;
8. stage the verified payload and manifest in a temporary directory and atomically rename it into app-private support storage;
9. expose installed packs for offline use, and delete installed or partial packs by book/version;
10. remove withdrawn local book directories when `purgeWithdrawnBooks()` is called (also called before listing installed packs).

The service stores raw provider content files in app-private support storage; it does not create a second user-domain database. User settings, progress, notes and bookmarks remain in Drift and are not touched by pack deletion.

## 4.1 Partial-download recovery invariants

- The store places an incomplete compressed pack beside its target version directory as `.part`, with a `.part.meta` JSON sidecar.
- Resume is allowed only when the sidecar's book ID, dump version, official download URI, compressed byte count and expected SHA-256 all match the requested descriptor.
- A resumed HTTP 206 response must provide a numeric `Content-Range` starting at the existing byte count, ending at the final byte, and declaring the descriptor's exact total length. Unknown totals and mismatched ranges are rejected.
- User cancellation aborts the in-flight request and keeps partial bytes plus the sidecar. A retry resumes that same descriptor. Deleting the pack also deletes both partial files.
- A pack becomes visible as installed only after exact byte-count verification, SHA-256 validation, gzip/JSON/book/version/ayah-reference validation, and atomic installation of its payload and manifest.

## 4. Important implementation boundary

This PR adds the isolated storage and validation foundation only. It does **not**:
- include any tafsir payload;
- declare Al-Muyassar or Jalalayn approved;
- integrate an in-app download screen or global route;
- alter `lib/features/quran_study/**`, the Drift schema, `pubspec.yaml`, or the shared content-source register.

A UI/catalogue integration must only add descriptors after issue #61 is closed for the exact edition. The default tafsir selection must use a separately validated full-coverage report; optional editions may have documented coverage gaps, but the reader must clearly expose “no separate explanation” rather than inventing text.

## 5. Current official source links

- Official dumps and manifests: https://api.quranpedia.net/dumps?lang=en
- Official API schema and usage policy: https://api.quranpedia.net/
- Official data licence: https://api.quranpedia.net/dumps/LICENSE.md
- Delta changes and book removals: https://api.quranpedia.net/v1/changes?since=2026-11-30
