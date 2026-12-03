# Athaar — Firebase Cloud Messaging setup

Firebase project: qrcode-4be6b.

## Firebase Console

1. Keep the project on the Spark plan. The notification design no longer deploys Cloud Functions and does not require Blaze or a payment card.
2. Do not enable Anonymous Authentication for app users. Ordinary users subscribe to an FCM topic and have no Firebase Auth identity.
3. Enable Email/Password only for manually provisioned administration accounts. Do not expose public administrator registration.
4. Keep the existing default Cloud Firestore database.
5. Configure Cloud Messaging. For iOS, upload an APNs authentication key and enable Push Notifications and Background Modes → Remote notifications in the Runner target.
6. Confirm Android and iOS Firebase app registrations use com.athaar.athaar.

## Free server-side sender

The sender is a GitHub Actions workflow, not a Firebase Cloud Function. It polls queued campaigns every five minutes and sends through FCM using Google Workload Identity Federation. It uses short-lived credentials; no service-account JSON key is created or stored.

Follow docs/free-notification-backend.md to:
- create a Google Workload Identity pool/provider restricted to 7thramzy/atharapp on main;
- create the least-privilege worker service account;
- add GCP_WIF_PROVIDER and GCP_SERVICE_ACCOUNT repository secrets;
- deploy Firestore rules and indexes.

No Firebase billing upgrade is required. Firestore, FCM and GitHub Actions quotas still apply. Scheduled runs are best-effort and may be delayed.

## Provision administrator accounts

1. In Firebase Authentication, create named administrator accounts manually.
2. Copy the Firebase Auth UID.
3. In Google Cloud Shell, use the repository script with Application Default Credentials. The script is only a trusted-operator utility; it is not deployed as a client endpoint.

```bash
cd functions
npm install
gcloud config set project qrcode-4be6b
gcloud auth application-default login
node scripts/set-admin-claims.mjs FIREBASE_AUTH_UID admin
# Or grant broadcast-only manager access:
node scripts/set-admin-claims.mjs FIREBASE_AUTH_UID notification_manager
```

4. Sign out and sign back in so the user receives refreshed custom claims.

Roles:
- admin: create campaigns, view history, broadcast to all opted-in devices.
- notification_manager: create broadcasts to all opted-in devices and view history.

The mobile app currently supports broadcast-only campaigns. No individual-user targeting or recipient directory exists.

The admin notification entry is hidden in Settings unless the current signed-in, non-anonymous Firebase user has the admin or notification_manager custom claim. The admin route also validates claims after login. The client-side role check only controls the interface. Firestore rules enforce roles on every campaign read/create.

## First-launch permission and delivery

On the first app launch, Athaar requests OS notification permission after the initial screen is rendered. If permission is granted and the user enables admin announcements in notification settings, the app subscribes to the shared FCM topic `athaar_admin_broadcasts`. It does not create an Auth identity or write a token or user record to Firestore. If permission is denied, no token is registered; the app records that the first-launch prompt was handled and does not repeatedly prompt on later launches. Users can opt in or out from the Athaar notification settings screen. Opt-out unsubscribes the installation from the FCM topic. Local morning/evening reminders remain separately controlled by the user.

The worker sends one topic message per campaign. FCM acceptance does not prove delivery or reading on each device; offline devices may miss the broadcast.

## Production validation

- Verify unauthenticated and non-admin campaign writes are denied.
- Verify non-admin users cannot read or create campaigns.
- Verify no anonymous Auth identities or per-device Firestore records are created by app installs.
- Test opt-in/out, token refresh, invalid-token cleanup and Android foreground/background/terminated states.
- Configure APNs before iOS remote notification tests.
- Deploy App Check in monitoring mode, then enforce after verifying supported app versions.
- Never place Admin SDK keys, FCM server keys or APNs private keys in Flutter assets or source control.

## Credential hygiene

A Firebase Admin SDK service-account JSON key was previously shared in a chat upload. Revoke that exposed key in Google Cloud Console → IAM & Admin → Service Accounts → Keys. The free GitHub Actions worker uses OIDC and does not need that private key. Do not upload replacement private keys.
