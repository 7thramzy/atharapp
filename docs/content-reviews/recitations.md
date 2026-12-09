# Athaar recitation audio rights review

**Review date:** 2026-12-09  
**Product scope reviewed:** non-commercial, personal and educational listening  
**Current app behavior:** online ayah streaming and user-initiated private full-surah downloads  
**Decision:** conditionally permitted for AlQuran Cloud service use under its current terms; not a blanket commercial or redistribution license.

## Provider terms reviewed

AlQuran Cloud terms: https://alquran.cloud/terms-and-conditions  
Terms page last updated: 2026-11-13 (rechecked 2026-12-09).

The current terms state that recitations remain copyrighted by their reciters; streaming, embedding and downloading are permitted for personal and educational use. They also explicitly say that reciters may ask for their recordings to be removed when used in a commercial product, and ask clients to cache audio on their side. This is a conditional permission, not an unrestricted or irrevocable commercial licence.

This is not a transfer of copyright to Athaar. The permission is limited by the stated personal/educational scope and underlying reciter copyright.

## Use matrix

| Provider / recording set | Stream | Private on-device download/cache | Bundle in installer | Re-host / mirror | Commercial product | AI training/evaluation |
|---|---|---|---|---|---|---|
| AlQuran Cloud catalogue editions | Allowed for personal/educational use | Allowed for personal/educational use; user initiated; private app storage | Not approved | Not approved | Conditionally permitted by the current terms, but each reciter may request removal | Blocked absent separate recording/dataset permission |
| EveryAyah recordings | Blocked pending recording-specific terms and rights evidence | Blocked | Blocked | Blocked | Blocked | Blocked |
| QUL audio resources | Research required per exact resource record | Research required per exact resource record | Blocked pending rights | Blocked pending rights | Blocked pending rights | Blocked pending rights |

## Reciter / edition controls

The AlQuran Cloud API returns a dynamic edition catalogue. Athaar selects an edition by its provider identifier and shows the provider's Arabic/English reciter name. Downloads are stored under the edition identifier in app-private storage.

For each selected edition, Athaar must retain and display the provider, exact edition identifier, reciter name and source. It must support disabling unavailable/withdrawn editions and deleting the relevant downloaded files. Public catalogue availability is not a separate license grant from each reciter.

## Athaar implementation constraints

- Online playback is user-initiated.
- Full-surah downloads are user-initiated and stored in app-private storage.
- Do not export downloaded MP3s, upload them to Athaar servers, mirror/re-host them, or place them in the installer/repository.
- Do not use playback audio for model training, ASR evaluation, voice identification, or biometric processing.
- Do not represent a recording as public domain or owned by Athaar.
- Recheck terms at each release and before any monetization.
- Provide a removal/disable path if the provider or reciter withdraws a recording.

## Engineering QA status

Automated tests cover mocked download responses, bitrate fallback, empty-file rejection, edition/path validation, file listing and deletion. They do not prove real MP3 decoding, offline playback after process restart, or background/lock-screen/Bluetooth/audio-focus behavior on hardware.

See `docs/qa/audio-device-test-plan.md`. Physical-device QA remains NOT RUN until real devices are available and evidence is attached.

## Sources

- AlQuran Cloud terms: https://alquran.cloud/terms-and-conditions
- AlQuran Cloud API: https://alquran.cloud/api
- EveryAyah: https://everyayah.com/
- QUL resource catalogue: https://qul.tarteel.ai/resources

## Open/free alternatives reviewed on 2026-12-09

- **AlQuran Cloud / Islamic Network remains the selected provider for the current personal and educational release.** Its official terms explicitly allow streaming, embedding and downloading for personal and educational use, and request downstream caching. The same terms warn that reciters may ask for removal if the audio is used in a commercial product. Athaar therefore keeps downloads user-initiated and private, never bundles or re-hosts the recordings, and must re-check each release.
- **MP3Quran API is not selected as a redistributable source.** Public API availability is not a recording licence; the API documentation does not provide a clear general redistribution grant for all reciters/recordings. Do not mirror or bundle MP3Quran audio based only on its API.
- **Copyright Free Sadaqah** states that its original recordings are dedicated under CC0 1.0 and may be used in apps, including monetized projects. However, the currently accessible catalogue did not expose a verifiable, versioned 114-surah manifest and per-file rights evidence to the automated review. It is recorded as a promising supplementary source, not yet selected as the complete default reciter pack.
- **Wikimedia Commons — Aaqib Azeez** identifies most files in the reciter category as CC0, but the category contains a mixture of full-surah and partial-ayah recordings and is not a verified complete 114-surah edition. It may be used only file-by-file after checking each file's own licence page and verifying completeness; it is not a replacement for the current full-surah provider.

### Final source decision

The app has a usable, free, personal/educational recitation source and a private offline cache path today. No full 114-surah CC0 corpus with a pinned manifest and per-file provenance was verified in this review. Do not claim that a partial CC0 collection is a complete Quran reciter. If Athaar's distribution becomes commercial, obtain a direct written grant from the selected reciters/rights holders or switch to a verified complete CC0 corpus before release.
