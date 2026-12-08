# Athaar — administrator push notifications

## Delivery model

Athaar keeps all personal reading, memorization, adhkar, notes, and progress data in Drift/SQLite on the user's device. Ordinary users do not create accounts and are never signed in anonymously.

Live administrator broadcasts are restored through Firebase Cloud Messaging (FCM) topic delivery:
- Users explicitly enable or disable administrator announcements in Notifications & Reminders settings.
- Opted-in Android/iOS installations subscribe to the shared `athaar_admin_broadcasts` FCM topic.
- No end-user Firebase Auth identity, Firestore profile, recipient directory, or per-device token record is created by Athaar.
- Admins authenticate separately with provisioned Firebase Email/Password accounts and server-assigned custom claims.
- The admin console creates campaigns in Firestore; a GitHub Actions worker sends queued or scheduled campaigns to the FCM topic.
- FCM acceptance is not proof that every device received or read the notification. Devices offline at send time may not display it.

## Admin workflow

1. Provision a dedicated Firebase Auth account for each administrator; do not expose public registration.
2. Assign the `admin` or `notification_manager` custom claim from a trusted operator environment using `functions/scripts/set-admin-claims.mjs`.
3. Open Settings → إدارة إشعارات أثَر and sign in with the provisioned admin account.
4. Create, preview, save, schedule, publish, cancel, and review campaigns.
5. The worker polls every five minutes and processes up to five campaigns per run. Scheduling is best-effort and can be delayed.

The current first-release UI sends broadcasts to all opted-in installations only. It does not offer individual-user targeting because Athaar does not maintain user identities or a recipient list.

## User controls and local reminders

- Push announcements are optional and can be disabled at any time from notification settings.
- Local adhkar/wird reminders remain independently scheduled on-device and work without internet.
- Denying push permission must not block reading or other core features.
- Push delivery requires internet and the Firebase/APNs platform configuration. It is not available while a device is offline.
- FCM handles technical delivery tokens and topic membership. Athaar does not use them as an app account or link them to personal reading activity.

## Security and operations

- Firestore rules allow campaign reads/writes only to accounts with server-assigned admin roles.
- No Firebase Admin SDK private key, FCM server key, or APNs private key is shipped in Flutter or committed to the repository.
- GitHub Actions authenticates to Google Cloud through Workload Identity Federation using short-lived credentials.
- The worker accepts only the `all_opted_in` audience and sends to the fixed FCM topic.
- Keep notification text free of personal or sensitive user data.
- Test opt-in/out, foreground display, background/terminated delivery, Android 13+ permission handling, and iOS APNs on physical devices.
