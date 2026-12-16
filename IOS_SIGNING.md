# iOS IPA signing with AppleJR certificate in ESign

## Intended build and signing flow

The GitHub Actions iOS build creates a **clean, unsigned, ESign-ready IPA**. Installability signing is performed on the user's device in ESign with the user's AppleJR free certificate and its matching provisioning profile, as supplied by AppleJR.

The workflow does not require a paid Apple Developer account, a P12 upload, a certificate password, or GitHub signing secrets. Do not add certificate/private-key material to GitHub Actions or send it in chat.

## Build artifact

Download the artifact named **REIN-MLBB-Converter-ESign-Ready-IPA**. It contains:

`Payload/REINMLBBConverter.app`

The app Bundle ID is `com.rein.mlbbconverter`. The packaging step validates the IPA layout, Bundle ID, executable, and that stale embedded provisioning profiles and resource-signature folders are absent before upload.

## Signing in ESign

1. Import the AppleJR certificate into ESign using AppleJR's normal import process.
2. Select the matching AppleJR provisioning profile when the certificate package provides one.
3. Sign the ESign-ready IPA with the AppleJR certificate/profile pair. Keep the Bundle ID as `com.rein.mlbbconverter`; do not replace it with a random bundle identifier.
4. Allow ESign to sign the app and its embedded frameworks.
5. Install the newly signed IPA produced by ESign, not the unsigned GitHub artifact.

**Provisioning profile option:** For a certificate/profile pair that requires an embedded profile for device installation, turn **Exclude MobileProvision** off. The resulting signed app should contain `Payload/REINMLBBConverter.app/embedded.mobileprovision`. Only use the exclusion option when AppleJR's own current instructions explicitly say that its certificate/profile setup does not require an embedded profile.

## Installation checks

A successful `Signed OK` message alone does not prove that iOS will install the app. The selected profile must be valid for this app's Bundle ID and signing certificate, and any device-registration restrictions must be satisfied. The embedded profile must not be accidentally removed when the profile requires embedding.

The build deliberately stops before signing. GitHub does not attempt to sign with a paid Apple account or with credentials belonging to the user.
