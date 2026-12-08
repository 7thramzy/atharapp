# Athaar Privacy Notice — Draft for Owner Review

**Status: DRAFT — NOT FOR PUBLICATION**  
**Last reviewed against the current feature branch:** 2026-12-06  
**Application:** Athaar (أَثَر)

> This is an engineering disclosure draft based on the current source tree. It is not legal advice. The owner must complete the operator identity, jurisdiction, contact details, retention and legal review before publishing it or submitting the app to a store.

## 1. Who operates Athaar

- Legal/operator name: **[OWNER MUST COMPLETE]**
- Country and business/contact address: **[OWNER MUST COMPLETE]**
- Privacy contact email: **[OWNER MUST COMPLETE]**
- Public support website: **[OWNER MUST COMPLETE]**

Do not publish this notice while these fields are incomplete.

## 2. Accounts, cloud storage, and local-first design

Ordinary users do not need to create an Athaar account or sign in. The current release design does not create Firebase Auth identities, user profiles, or Firestore records for ordinary installations. User-owned reading and learning records are stored in the app's local Drift/SQLite database. There is no account-based cloud backup, personal-data synchronization, or cross-device sync.

Administrator accounts are separate, manually provisioned accounts used only to access the protected notification-management console. They are not required for ordinary app use.

## 3. Information stored on the device

Local app data may include:
- Reading position, Quran navigation state, bookmarks, and private notes.
- Memorization and revision history, tasmi practice-session metadata, points, and local learning progress.
- Adhkar counters, favorites, reminders, and application settings.
- User-selected recitation downloads, stored in app-private support storage.
- The pinned on-device tasmi recognition model and tokenizer files, downloaded on request and cached in app-private support storage.

Tasmi microphone recordings are temporary WAV files in the operating system's temporary directory. The app processes them locally and attempts to delete them after analysis, cancellation, or feature disposal. The separate audio-capture practice screen also uses temporary files and removes stale captures when that feature is prepared. Temporary-file cleanup is best-effort; the owner must verify behavior after abrupt process termination on real devices.

These local records are not intentionally uploaded to an Athaar-operated server. The current implementation does not provide account-based recovery or cloud backup. Users should not assume local records survive uninstalling, device loss, or clearing app data. User-selected local export/backup and restore are separate file operations initiated by the user.

## 4. Microphone and on-device recitation assessment

The app requests microphone permission only when the user starts a recording or tasmi session. It records audio locally as mono WAV at 16 kHz for the selected passage. The pinned Sherpa-ONNX recognition model runs on the device using the CPU; the recording is not sent to the model provider or to an Athaar server.

The recognition model and tokenizer are downloaded from a pinned public Hugging Face revision when the user chooses to prepare the tasmi engine. The model files are cached locally. The model download provider may receive the device IP address, request headers, and requested model-file URLs.

Tasmi results are described as estimated text matching for practice only. They are not a judgement of Quran recitation correctness, Tajweed, or religious correctness. Low-confidence results should be treated as uncertain.

## 5. Network requests and third-party providers

Some optional study features and administrator broadcasts require an internet connection.

| Feature | Provider | Request behavior |
|---|---|---|
| Quran Arabic text | Tanzil Project | The approved Uthmani v1.1 text is bundled locally; core reading does not require a request to Tanzil at runtime. |
| Tafsir | jsDelivr-hosted pinned Al-Jami' Al-Wajiz data release | The selected surah/ayah resource is requested when the user opens the relevant study content. |
| Translation catalogue and selected ayah translation | QuranEnc | The catalogue and selected translation/ayah are requested when the user opens translation content. |
| Reciter catalogue and ayah audio metadata | AlQuran Cloud API | Requested when the user opens recitation choices or starts online playback. |
| Full-surah recitation download/playback | AlQuran Cloud / Islamic Network CDN | Audio is requested after the user initiates playback or a download. |
| Tasmi recognition model | Hugging Face | Pinned model and tokenizer files are downloaded only when the user prepares the on-device recognition engine. No recording is uploaded. |
| Optional administrator push broadcasts | Firebase Cloud Messaging (Google Firebase) | After explicit opt-in, the installation creates an FCM registration token and subscribes to the shared `athaar_admin_broadcasts` topic. No ordinary-user Firebase Auth identity or per-device Firestore recipient record is created. |

Network providers may receive the device IP address, technical request headers, connection metadata, and requested resource identifiers (which may include a surah, ayah, edition, or model-file name in the URL). Their independent logging and retention are governed by their own terms and privacy practices.

The app does not intentionally send private notes, bookmarks, memorization progress, adhkar counts, tasmi recordings, or the local database to the content providers listed above.

## 6. Push notifications and local reminders

Local reminders are scheduled by the operating system and remain separate from remote push notifications.

Remote administrator broadcasts are optional. Push permission is not requested automatically at startup. If the user enables administrator announcements in Settings and grants OS permission, Firebase Cloud Messaging creates a technical registration token and manages the installation's subscription to the shared broadcast topic. This subscription is not linked to an Athaar user account or reading activity. Firebase may process device/app identifiers, token and topic membership, IP address, and delivery metadata to provide the messaging service.

Users can opt out in Settings. The app attempts to unsubscribe from the topic, delete the FCM token, and disable automatic token initialization. FCM acceptance does not guarantee that an offline device receives a message or that a user reads it. Remote announcements require network connectivity and the operating system's notification permission.

## 7. Analytics, advertising, and payments

The current source review did not identify an Athaar analytics SDK, advertising SDK, or payment SDK. This is not a guarantee that no third-party platform component collects technical data. A final dependency, native manifest, SDK, and release-artifact audit is required before publication. Do not describe the app as free of all tracking or third-party processing unless that audit confirms it for every shipped platform and build variant.

## 8. Content, audio, and licensing

The application uses locally bundled Quran text under its source-specific terms and online providers for selected tafsir, translations, and recitations. The About/Sources area records resource status and limitations. Some resources are blocked pending exact asset or edition-level rights review and must not be distributed until cleared. Provider access does not itself grant Athaar permission to redistribute content offline.

## 9. Security and retention

Local records are stored within application-managed storage. The architecture is designed to avoid sending private learning records to an Athaar server. No system can guarantee absolute security. Device access controls, operating-system security, backup behavior, and device compromise may affect locally stored information.

Temporary microphone recordings are deleted after processing or feature cleanup on a best-effort basis. Recitation downloads and model files are separate cached resources and can remain in app-private storage until the user deletes them or removes app data. Firebase and content providers control their own service-side logs and retention.

## 10. User choices and deletion

- Core local reading and progress features do not require an Athaar account.
- Microphone use requires an explicit recording action and OS permission.
- The tasmi model is downloaded only after the user chooses to prepare the engine.
- Remote admin broadcasts are opt-in and can be disabled from Settings.
- Users can delete downloaded recitation files and clear app data using app/OS controls.
- Users can export or restore a local backup through explicit file selection.
- Network-dependent tafsir, translations, model downloads, and online audio may be unavailable offline unless the relevant resource is already cached or downloaded.

Before public release, the owner must verify a complete in-app deletion/reset path for all local learning data and document the exact behavior of OS backups on Android and iOS.

## 11. Changes to this notice

This notice must be updated whenever the application adds or changes an account, synchronization, microphone, recording, speech model, analytics, crash reporting, advertising, payment, messaging, or other feature that changes data collection or sharing.

## 12. Owner completion checklist

- [ ] Enter the legal operator name and country.
- [ ] Enter a monitored privacy contact email and support URL.
- [ ] Review final Android and iOS permission manifests and transitive SDKs.
- [ ] Verify temporary recording cleanup after force-stop, crash, and low-storage conditions.
- [ ] Verify FCM opt-in/out and provider disclosures on physical Android and iOS devices.
- [ ] Confirm backup behavior and complete local-data deletion/reset on each platform.
- [ ] Recheck all third-party providers' current privacy notices and terms.
- [ ] Obtain jurisdiction-specific legal review.
- [ ] Publish a stable public HTTPS URL and link it from the app and store listings.
- [ ] Re-review after every material data-flow change.

**Publication gate:** this document remains a draft. Do not publish it or submit the app until the owner details, provider review, platform tests, and legal review are complete.
