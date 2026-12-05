# Production signing for Athaar

This document configures signing without committing private keys or certificates to Git.

## Android — Google Play upload key

1. Confirm the final application ID in Google Play Console. The repository currently uses `com.athaar.athaar`; do not change it after the first public upload.
2. Generate an upload key on a trusted computer and keep an encrypted backup:

   ```bash
   keytool -genkeypair -v -keystore athaar-upload.jks -keyalg RSA -keysize 4096 -validity 10000 -alias athaar-upload
   ```

3. Convert the file locally to Base64:

   ```bash
   base64 -w 0 athaar-upload.jks
   ```

4. In GitHub → Settings → Environments → `production`, add:
   - `ANDROID_KEYSTORE_BASE64`
   - `ANDROID_KEY_ALIAS`
   - `ANDROID_KEYSTORE_PASSWORD`
   - `ANDROID_KEY_PASSWORD`

5. Run **Android production signed release** from `main`. It builds a signed AAB and ARM64 APK, verifies signatures and the production Internet permission, and uploads artifacts. It does not publish to Google Play automatically.

Ordinary CI artifacts remain test-only. A release-mode APK built without the production keystore is not a Play Store release.

## Windows — Authenticode

Obtain a trusted code-signing certificate with its private key in PFX format. Add these secrets to the GitHub `production` environment:
- `WINDOWS_SIGNING_PFX_BASE64`
- `WINDOWS_SIGNING_PFX_PASSWORD`

The Windows production workflow builds the app and installer, signs the executable and installer using SHA-256 plus an RFC 3161 timestamp, verifies signatures, and uploads artifacts. The certificate must contain the Code Signing EKU and chain to a trusted certificate authority. A valid signature does not guarantee immediate SmartScreen reputation.

## iOS — Apple App Store distribution

A simulator build is unsigned and is not a distributable iOS app. The feature branch now contains a protected manual workflow at `.github/workflows/ios-production-release.yml` and a detailed setup guide at `docs/ios-production-signing.md`.

The iOS workflow creates a signed App Store IPA artifact; it does not upload the IPA to App Store Connect or submit it for review. It requires an Apple Developer Program team, an Apple Distribution certificate with private key, and an App Store provisioning profile for `com.athaar.athaar` with production APNs entitlement.

Add these secrets to GitHub Settings → Environments → `production`:
- `APPLE_TEAM_ID`
- `IOS_DISTRIBUTION_CERTIFICATE_BASE64`
- `IOS_DISTRIBUTION_CERTIFICATE_PASSWORD`
- `IOS_PROVISIONING_PROFILE_BASE64`
- `IOS_KEYCHAIN_PASSWORD`

The workflow validates the profile's team, bundle identifier, expiry, App Store distribution flag, and `aps-environment=production`; imports the certificate into a temporary keychain; builds and verifies the signed IPA; and removes temporary signing material. It runs manually from `main` only. The workflow has not yet been run with real Apple signing secrets.

Follow `docs/ios-production-signing.md` for safe local Base64 conversion and release steps. Never paste certificates, private keys, provisioning profiles, or passwords into chat, issues, source files, or logs.

## Security requirements

- Never commit JKS, keystore, P12, mobileprovision, passwords, Base64 secrets, or API keys.
- Never send signing credentials in chat messages, issue comments, pull requests, or logs.
- Keep secure offline backups of private keys. Loss of an Android upload key or Apple signing identity can block future updates.
- Rotate signing identities only through the relevant platform's official process.
- Store secrets in GitHub Environment secrets, not in repository files or workflow literals.
