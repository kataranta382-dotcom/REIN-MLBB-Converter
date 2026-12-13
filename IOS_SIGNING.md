# iOS IPA signing for REIN MLBB Converter

The normal iOS build intentionally creates an unsigned archive first. When all signing secrets below are configured, the workflow exports a second artifact named REIN-MLBB-Converter-Signed-IPA using Xcode's manual signing/export process and validates the resulting IPA.

## Required GitHub Actions secrets

In the repository, open Settings → Secrets and variables → Actions and add:

- IOS_CERTIFICATE_P12_BASE64: Base64 contents of a .p12 that includes the signing certificate and its private key.
- IOS_CERTIFICATE_PASSWORD: Password used when exporting that .p12.
- IOS_PROVISIONING_PROFILE_BASE64: Base64 contents of the .mobileprovision profile.

Do not commit a .p12, private key, password, or provisioning profile to the repository. Do not send the private key or password in chat. Use only a certificate and profile you are authorized to use.

Example base64 generation (macOS):
```sh
base64 -i signing.p12 | tr -d '\n'
base64 -i REIN_MLBBConverter.mobileprovision | tr -d '\n'
```
Paste each output into its corresponding Actions secret. PowerShell equivalent:
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("signing.p12"))
[Convert]::ToBase64String([IO.File]::ReadAllBytes("REIN_MLBBConverter.mobileprovision"))
```

## Profile requirements

The app bundle identifier is com.rein.mlbbconverter. The provisioning profile must authorize that exact App ID (or a compatible wildcard), be unexpired, and match the signing team and certificate. For direct installation, use either:

- a Development profile with the target iPhone/iPad UDID registered in the profile;
- an Ad Hoc profile with the target iPhone/iPad UDID registered in the profile; or
- an Enterprise profile issued to the organization distributing the app.

The workflow distinguishes Development from Ad Hoc using the profile's get-task-allow entitlement. An App Store-only profile is not a direct-install profile. Register the target device and regenerate the profile whenever its device list or signing certificate changes.

## Build outputs and validation

Every successful iOS build keeps the unsigned IPA as a fallback. When the three secrets are present and valid, it also uploads REIN-MLBB-Converter-Signed-IPA. The signing step checks the profile App ID, expiry, device/enterprise distribution type, imported signing identity, embedded profile, bundle ID, Team ID, and the app plus nested framework code signatures.

If no signing secrets are configured, the workflow reports IOS_SIGNING_SKIPPED and uploads only the unsigned artifact. A Signed OK message from a third-party signer alone is not proof of installability: its output must retain the matching embedded.mobileprovision profile. In KSign, do not enable Exclude MobileProvision for a device/enterprise-signed IPA.
