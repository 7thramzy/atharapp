# Athaar — Firebase Cloud Messaging and secure administration

## Firebase project prerequisites

Project: `qrcode-4be6b`.

1. Enable **Authentication → Sign-in method → Anonymous**. This creates a pseudonymous UID only when a user explicitly opts in to remote notifications.
2. Enable **Email/Password** authentication for the small, manually provisioned administration team. Do not expose public account creation in the app.
3. Create the default **Cloud Firestore** database.
4. Enable **Cloud Messaging**.
5. For iOS, upload an APNs authentication key in Firebase Project Settings → Cloud Messaging. Enable Push Notifications and Background Modes → Remote notifications for the Runner target.
6. Add/verify the existing Android and iOS app registrations with ID `com.athaar.athaar`. The native Firebase client configuration files are app identifiers, not Admin SDK credentials.

## Backend deployment

Cloud Functions for Firebase (2nd gen) requires the Firebase **Blaze** billing plan. Usage may fit within included quotas, but a billing account must be attached before deployment. Review budget alerts and quotas before enabling production sending.

From the repository root, with Node.js 22, npm and Firebase CLI installed:

```bash
cd functions
npm install
npm run build
cd ..
firebase use qrcode-4be6b
firebase deploy --only functions,firestore:rules,firestore:indexes
```

The Functions runtime uses its Google-managed service identity and Firebase Admin SDK application-default credentials. **Do not create, download, commit, or place a service-account JSON key in Flutter or this repository.** Grant the runtime service identity only the Firebase permissions needed for Firestore and FCM.

## Provisioning administrators (manual, trusted operator only)

1. In Firebase Console → Authentication, create the named administrator accounts. Disable public sign-up in any custom interface; only trusted operators create admin accounts.
2. Copy the Firebase Auth UID of the account that should receive a role.
3. In Google Cloud Shell for project `qrcode-4be6b`, use the repository script with Application Default Credentials:

```bash
cd functions
npm install
gcloud config set project qrcode-4be6b
gcloud auth application-default login
node scripts/set-admin-claims.mjs FIREBASE_AUTH_UID admin
# or:
node scripts/set-admin-claims.mjs FIREBASE_AUTH_UID notification_manager
```

4. Ask that user to sign out and sign in again so Firebase refreshes the custom claims.

Roles:
- `admin`: create campaigns, view history, and target one specific Firebase Auth UID or all opted-in devices.
- `notification_manager`: create broadcasts to all opted-in devices and view campaign history; individual-user targeting is denied by the server.

The callable backend verifies the custom claim on every privileged operation. The client-side role check only controls the interface and is not the security boundary.

## User opt-in and delivery

The user must enable “استقبال إعلانات وتنبيهات الإدارة” in the notification settings. The app then creates an anonymous Firebase Auth identity, requests notification permission, and registers the FCM token with the authenticated backend. Opt-out disables the user's registered device tokens server-side.

Campaign audiences:
- All opted-in installations.
- One Firebase Auth UID (all opted-in devices registered to that UID).

The sender is a Cloud Function. The app contains no FCM server key, service-account private key, or privileged send endpoint. Firestore rules deny direct client access to campaign, device-token, preference and throttle records.

## Operational limits and status semantics

- Title: maximum 80 characters. Body: maximum 500 characters.
- Campaigns are throttled to one creation per administrator every 15 seconds.
- A campaign is limited to 10,000 registered devices.
- Invalid/unregistered tokens are removed during processing.
- Campaign history retains creator UID, audience, timestamp, status, target count, FCM accepted/failed counts and a bounded error code.
- “Accepted by FCM” means Firebase accepted the send request. It does **not** prove device delivery, display, or reading. FCM delivery receipts/read receipts are not implemented.
- Admin UI currently supports immediate send, all opted-in devices, one UID, and the latest 50 campaign records. Scheduling, segments, cancellation, per-device delivery receipts and admin-user management UI are not part of this first complete backend slice.

## Required validation before production

- Deploy to a non-production Firebase project first.
- Test unauthenticated and non-admin calls are denied.
- Test admin and notification_manager claims, user-target validation, opt-out, token refresh, invalid token cleanup, and rate limiting.
- Verify that direct Firestore reads/writes from a client are denied.
- Test Android/iOS foreground, background and terminated states on physical devices.
- Configure APNs before iOS push testing.
- Configure Firebase App Check for supported clients before opening broad production access; roll it out in monitoring mode first, then enforce after verification.
- Update the privacy notice to describe pseudonymous Firebase Auth IDs and FCM token processing.

## Security note

A Firebase Admin SDK service-account private key was previously exposed in a chat upload. It must be revoked in Google Cloud Console → IAM & Admin → Service Accounts → relevant account → Keys. The new implementation does not use that key. Keep all Admin SDK credentials in managed runtime identity, never in app assets or source control.
