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

Android / Termux:
```sh
pkg install coreutils
base64 -w 0 signing.p12 > signing.p12.base64.txt
base64 -w 0 REIN_MLBBConverter.mobileprovision > REIN_MLBBConverter.mobileprovision.base64.txt
```
Open each generated text file and copy its entire contents into the matching GitHub Actions secret. Keep the original P12 password only in `IOS_CERTIFICATE_PASSWORD`; never put it in either base64 file or commit it to the repository.

## Profile requirements

The app bundle identifier is com.rein.mlbbconverter. The provisioning profile must authorize that exact App ID (or a compatible wildcard), be unexpired, and match the signing team and the exact certificate contained in the P12.

The workflow does **not** force Apple's 7-day Personal Team signing model. A valid certificate/profile pair with a longer validity period (including a 1-year certificate, when legitimately issued) can be used. The profile's own expiration is checked separately; a 1-year certificate does not make an expired or mismatched profile valid.

For direct installation, use one of these profile types:

- a Development profile with the target iPhone/iPad UDID registered in the profile;
- an Ad Hoc profile with the target iPhone/iPad UDID registered in the profile; or
- an Enterprise profile issued to the organization distributing the app.

The workflow distinguishes Development, Ad Hoc, and Enterprise from the profile entitlements. An App Store-only profile is not a direct-install profile. The signing script checks that the P12 contains a valid code-signing identity whose SHA-1 fingerprint is also present in the provisioning profile's DeveloperCertificates list, then pins Xcode export to that exact identity. It also verifies that the exported app uses the same certificate and embeds the same profile. Register the target device and regenerate the profile whenever its device list or signing certificate changes.

## KSign / ESign

When signing the IPA outside GitHub Actions with KSign or ESign, do not enable **Exclude MobileProvision** for a Development, Ad Hoc, or Enterprise profile. The signed app must contain:

`Payload/REINMLBBConverter.app/embedded.mobileprovision`

A log line such as `Signed OK` only confirms that the signer completed its operation; it does not prove that the profile, certificate, device UDID, and Bundle ID all match.

## Build outputs and validation

Every successful iOS build keeps the unsigned IPA as a fallback. When the three secrets are present and valid, it also uploads REIN-MLBB-Converter-Signed-IPA. The signing step checks the profile App ID, expiry, device/enterprise distribution type, imported signing identity, embedded profile, bundle ID, Team ID, and the app plus nested framework code signatures.

If no signing secrets are configured, the workflow reports IOS_SIGNING_SKIPPED and uploads only the unsigned artifact. A Signed OK message from a third-party signer alone is not proof of installability: its output must retain the matching embedded.mobileprovision profile. In KSign, do not enable Exclude MobileProvision for a device/enterprise-signed IPA.
