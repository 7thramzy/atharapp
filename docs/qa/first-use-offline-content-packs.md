# First-use offline content download behavior

Athaar keeps the installer compact and installs complete content packs into app-private storage the first time the user opens/selects an edition while connected.

## Runtime policy

- The canonical Quran text and core adhkar remain bundled and available immediately.
- Al-Jami' Al-Wajiz: on first opening the tafsir tab, download the three pinned ayah JSON shards and the surah-introduction file from the author's immutable Git revision. Verify the exact Git blob SHA-1, byte length, JSON structure, 6,228 ayah records, unique coordinates and 114 surah introductions. Keep the unchanged files in app-private storage. Later tafsir reads use the local pack.
- QuranEnc translations: when an edition is selected for the first time, download all 114 surah responses for that exact edition key and version in small concurrent batches. Validate every surah's ayah count, sequence, translation text and coordinates. Store the original response JSON per surah. A completed surah remains available after interruption; retry downloads only missing or invalid surahs. A new publisher version gets a separate directory, leaving the older edition usable.
- Quran recitations: retain the existing private, resumable surah downloads per reciter; downloaded recordings remain on-device and are played locally.
- Tasmi model: download the pinned model and tokens once, verify SHA-256, retain in app-support storage and perform recognition locally.
- Remote admin push delivery still requires connectivity. Received announcements are stored locally for later reading.

## User-facing expectations

- Explain that the first download needs an internet connection and storage.
- Never require a connection to read a fully installed pack.
- Do not replace a valid local pack with an incomplete update.
- Keep partial/complete downloads private to the app; provide deletion controls where the feature exposes them.
- Never silently rewrite publisher text, footnotes, tafsir text, model files or recitations.
- A missing source record remains unavailable; do not fabricate missing tafsir or translation text.

## Automated coverage

- Translation pack tests cover complete edition acquisition, coordinate validation, reuse without additional requests and reuse after store recreation.
- Tafsir pack tests cover pinned asset verification, local retrieval and repeated reads without another network request.
- Existing recitation tests cover local persistence, resumable downloads and offline playback.
- Tasmi model-store tests cover one-time downloads, cache reuse, corruption replacement and digest rejection.
