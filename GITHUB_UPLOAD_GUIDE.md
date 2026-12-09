# Upload REIN MLBB Converter to GitHub

1. Open https://github.com/new and sign in.
2. Repository name: `REIN-MLBB-Converter`.
3. Choose **Public** only after you have reviewed the source and third-party license / asset rights.
4. Do not add a README, `.gitignore`, or license from GitHub because this project already contains those files.
5. Create the repository.
6. On the repository page, choose **Add file → Upload files**.
7. Extract `REIN-MLBB-Converter-GitHub-Release.zip` on your device, then upload the project contents. Do not upload the ZIP as the only repository file.
8. Check that `ios/Runtime/` and any `.ipa`, `.p12`, `.mobileprovision`, or private signing file are not present.
9. Commit the upload with message `Initial REIN MLBB Converter source release`.

To publish a source release later, create and push a tag such as `v1.0.0`. The included GitHub Actions workflow will attach a source ZIP to a GitHub Release. It does not build an IPA.

An installable iOS IPA must be built on macOS with Xcode and signed using your own Apple Developer credentials. Do not publish the original ISHA IPA as the REIN binary: changing its bundle name or identifier invalidates its existing signature.
