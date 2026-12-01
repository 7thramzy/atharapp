# Athaar notification administration operations

## In-app administration

Open Settings → إدارة إشعارات أثَر on Android or iOS. Administrators sign in using an account provisioned by a trusted operator. The app does not provide public admin registration.

The panel supports:
- Immediate broadcast to all installations that opted in.
- Immediate notification to one Firebase Auth UID.
- Campaign history for the latest 50 sends, including queue status, target count, FCM-accepted count and FCM failures.

## Roles and authorization

- `admin`: create campaigns, read history, and target a specific Firebase Auth UID or all opted-in devices.
- `notification_manager`: create all-opted-in broadcasts and read history; the server rejects individual-user targeting for this role.
- All privileged calls verify Firebase Auth custom claims on the server.
- Firestore client access to notification collections is denied by security rules.
- Roles are assigned only by a trusted operator using the Admin SDK script described in `firebase-cloud-messaging-setup.md`.

## Delivery and audit

The server stores each campaign with its creator UID, audience, timestamp, status, target count, FCM result counts and bounded error information. FCM-accepted is not a device-delivery confirmation. Device tokens are stored server-side under a SHA-256 document identifier and are never returned to the app.

Opt-out marks all registered devices for that UID disabled. Re-enabling registers the current FCM token again. Invalid registration tokens are removed after FCM reports them as invalid.

## Operational safeguards

- Do not send confidential personal data in notification text.
- Preview Arabic title and body before sending.
- Avoid sending duplicate or unnecessary announcements.
- Firestore rules enforce title/body length and administrator roles. The worker enforces the daily campaign limit and 10,000-device ceiling.
- Keep Firebase project access restricted, enable MFA for console users, and monitor billing alerts.
- Never commit Firebase Admin SDK keys, APNs keys, or other server-side secrets.

## Not included yet

No scheduled campaigns, audience segments beyond all-opted-in and one UID, cancellation UI, per-device delivery/read receipts, in-app role assignment, or full analytics dashboard. FCM accepted/failed counts are the strongest delivery result represented in this release slice.
