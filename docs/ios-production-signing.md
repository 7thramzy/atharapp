# Athaar iOS production signing

The iOS production workflow creates a signed App Store IPA artifact. It does not upload the binary to App Store Connect or submit it for review.

Workflow: `.github/workflows/ios-production-release.yml`

## Prerequisites

- An active Apple Developer Program team.
- The registered iOS App ID `com.athaar.athaar` with Push Notifications enabled.
- An Apple Distribution certificate and its private key exported as a password-protected `.p12`.
- An App Store distribution provisioning profile for `com.athaar.athaar` that includes the production `aps-environment` entitlement.
- The certificate and profile must belong to the same Apple Developer Team.
- The profile must be unexpired and have `get-task-allow=false`.

## GitHub production environment secrets

Open repository Settings → Environments → production → Environment secrets. Add:

| Secret | Value |
| --- | --- |
| `APPLE_TEAM_ID` | The 10-character Apple Developer Team ID |
| `IOS_DISTRIBUTION_CERTIFICATE_BASE64` | Base64-encoded password-protected Apple Distribution `.p12` |
| `IOS_DISTRIBUTION_CERTIFICATE_PASSWORD` | Password used when exporting the `.p12` |
| `IOS_PROVISIONING_PROFILE_BASE64` | Base64-encoded App Store provisioning profile `.mobileprovision` |
| `IOS_KEYCHAIN_PASSWORD` | A new strong, temporary keychain password for the CI runner |

Do not paste certificates, private keys, provisioning profiles, or passwords into chat, source files, issue comments, or workflow logs.

To create the base64 values locally, run the following commands in a trusted terminal after exporting the matching files:

```bash
base64 < Athaar-Apple-Distribution.p12 | tr -d '\\n'
base64 < Athaar-AppStore.mobileprovision | tr -d '\\n'
```

Copy the output directly into the corresponding GitHub Environment secret fields. Do not commit the source files.

## Run

1. Confirm the secrets are configured in the `production` environment.
2. Confirm the App Store profile is for `com.athaar.athaar` and includes production APNs.
3. Open GitHub Actions → **iOS production signed release**.
4. Select the `main` branch and run the workflow.
5. Download the `athaar-ios-production-signed` artifact after all validation steps pass.

The workflow verifies the profile's Team ID, bundle identifier, expiry, App Store distribution flag, and production APNs entitlement before signing. It then verifies the resulting IPA signature, bundle identifier, and signed APNs entitlement and records the IPA SHA-256.

## Still required outside CI

- Install the IPA on a real iPhone/iPad through TestFlight or an approved distribution path.
- Test FCM opt-in/out and foreground/background/terminated delivery with the Firebase APNs key configured.
- Complete App Store Connect app metadata, age rating, privacy disclosures, screenshots, export compliance and review submission.
- Confirm all bundled fonts, Quran page assets, tafsir, translations, audio and other content are rights-cleared for the intended distribution.
