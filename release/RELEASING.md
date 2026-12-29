# Building and releasing Paperase

Run commands from the repository root. Put only source and project documentation in Git. Upload ZIP archives and their checksums as separate [GitHub Release assets](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases).

## macOS

Install Xcode or its Command Line Tools. Run `bash macos/check.sh`, then `bash macos/build.sh`. The ZIP in `dist/` contains a universal app for Apple Silicon and Intel. The default build is ad hoc signed and uses the `-preview` filename suffix. Set `BIODESK_RELEASE=1` to use the release filename. Signing status is recorded separately in `BUILD-STATUS.txt`.

For ordinary public distribution, obtain a Developer ID Application certificate and configure a local `notarytool` Keychain profile. Set `BIODESK_DEVELOPER_ID` and `BIODESK_NOTARY_PROFILE` when running the same build command. The build enables the hardened runtime, signs with a secure timestamp, submits to Apple, staples the ticket, and checks the result. Keep signing credentials outside the repository. See [Apple’s notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).

## Windows 11 x64

Use Node.js 22 or newer. Run `npm --prefix release ci --ignore-scripts`, `npm --prefix windows test`, and `node --test release/packaging.test.mjs`. Build with `node release/build-windows.mjs`. The resulting `dist/windows-x64-<version>/` folder contains the runnable `Paperase` directory, a start guide, and `BUILD-STATUS.txt`. Zip the folder's contents so each item is at the top level of the ZIP. Retain the bundled Electron and Chromium notices.

Sign the Windows executable using an Authenticode signing service or certificate and a trusted timestamp before promoting the build to stable. Verify the published executable with SignTool and update `BUILD-STATUS.txt` to reflect the signing result before creating the ZIP. Run the extracted build on Windows 11 x64 and verify startup, user-specific Codex login, issue generation, local follow-ups, and library migration. See [Microsoft SignTool](https://learn.microsoft.com/en-us/windows/desktop/seccrypto/signtool) and [SmartScreen reputation](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/smartscreen-reputation).

## Release checks

1. Test the extracted archives on the target operating systems, including a fresh user account and an upgrade with an existing library. Check scheduling after sleep and after opening the app past the configured time.
2. Check that each bundle contains only app files and distribution documentation. Inspect default instructions and confirm that no personal library, logs, settings, or credentials are present.
3. Compute SHA-256 checksums for the final ZIPs and upload `SHA256SUMS.txt` alongside them. Use a GitHub draft until the downloads and notes have been reviewed.
