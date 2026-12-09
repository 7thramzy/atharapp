# First-use offline content download behavior

Athaar keeps the installer compact. Content packs are installed into app-private storage only after the user explicitly confirms a download while connected; opening a tab or selecting an edition never starts a large download.

## Runtime policy

- The canonical Quran text and core adhkar remain bundled and available immediately.
- Al-Jami' Al-Wajiz: the tafsir tab checks local availability only. The user explicitly starts installation of the three ayah JSON shards and the surah-introduction file from the author's immutable Git revision (27,556,028 bytes). Verify exact Git blob SHA-1, byte length, JSON structure, 6,228 ayah records, unique coordinates and 114 surah introductions. Report progress, support cancellation/retry, stage verified files and use backup/rollback before replacing a prior file. Later tafsir reads use the local pack.
- QuranEnc translations: selecting an edition only selects it for display. The user explicitly starts installation of all 114 surah responses for that exact edition key and version in small concurrent batches. Validate every surah's ayah count, sequence, translation text and coordinates. Store the original response JSON per surah. Show completed-surah progress and actual received bytes, support cancellation/retry, and retain completed files after interruption. A new publisher version gets a separate directory, leaving the older edition usable.
- Quran recitations: retain the existing private, resumable surah downloads per reciter; downloaded recordings remain on-device and are played locally.
- Tasmi model: download the pinned model and tokens once, verify SHA-256, retain in app-support storage and perform recognition locally.
- Remote admin push delivery still requires connectivity. Received announcements are stored locally for later reading.

## User-facing expectations

- Explain that a requested download needs an internet connection and storage; never initiate it without an explicit action.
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
