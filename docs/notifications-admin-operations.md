# Athaar offline announcement publishing

## Delivery model

The first public release targets Android and iOS together and intentionally has no user accounts, device registrations, cloud recipient database, or remote push delivery. A device that is offline cannot receive a newly authored remote message. The app therefore displays reviewed administrator announcements that are bundled with a versioned app/content update.

## Publish an announcement

1. Review the announcement text, source, audience, and publication date.
2. Add an entry to `assets/content/announcements/announcements-v1.json`:
   - `id`: stable unique identifier;
   - `title`: short Arabic title;
   - `body`: approved announcement body;
   - `publishedAt`: ISO-8601 date.
3. Keep `schemaVersion` at 1 unless the parser changes; increment `contentVersion` for each content publication.
4. Run the announcement repository tests and the complete Flutter CI workflow.
5. Include the updated asset in the next reviewed release. The announcement appears after the user installs that app/content update.

## Local reminders

- Users create and manage their own adhkar/wird reminders in the app.
- Reminder schedules and notification permissions are device-local.
- Denying OS notification permission must not block reading or any other core feature.
- No reminder history, device token, reading progress, or personal activity is uploaded.

## Explicitly retired

The Firebase Auth/Firestore/FCM administration panel, anonymous sign-in, device-token registration, Firestore campaign collections, dispatch worker, and scheduled remote dispatcher were removed from the mobile release architecture by D-019. Do not reintroduce them without a new explicit product decision and privacy review.
