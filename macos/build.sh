#!/bin/bash
set -euo pipefail

project="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$project/.." && pwd)"
out="${1:-$repo/dist}"
version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$project/Packaging/Info.plist")"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
stage="$(mktemp -d "${TMPDIR:-/tmp}/biodesk-macos.XXXXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
app="$stage/portable/Paperase.app"
resources="$app/Contents/Resources"

mkdir -p "$out" "$app/Contents/MacOS" "$resources/Resources"
for arch in arm64 x86_64; do
    xcrun swiftc -parse-as-library -O -sdk "$sdk" -target "$arch-apple-macosx13.0" \
        -module-cache-path "$stage/cache-$arch" -file-prefix-map "$project=macos" \
        "$project"/Sources/BioDesk/*.swift -o "$stage/Paperase-$arch"
done
xcrun lipo -create "$stage/Paperase-arm64" "$stage/Paperase-x86_64" -output "$app/Contents/MacOS/Paperase"
xcrun lipo "$app/Contents/MacOS/Paperase" -verify_arch arm64 x86_64
cp "$project/Packaging/Info.plist" "$app/Contents/Info.plist"
for resource in digest-instructions.txt digest-schema.json digest-style-schema.json digest-translation-schema.json field-glossary.json; do
    cp "$project/Sources/BioDesk/Resources/$resource" "$resources/Resources/"
done
for localization in "$project"/Sources/BioDesk/Resources/*.lproj; do
    ditto "$localization" "$resources/Resources/${localization##*/}"
done
xcrun swiftc -sdk "$sdk" -module-cache-path "$stage/icon-cache" \
    "$project/Packaging/MakeIcon.swift" -o "$stage/make-icon"
"$stage/make-icon" "$resources/AppIcon.icns"

if [[ -n "${BIODESK_DEVELOPER_ID:-}" ]]; then
    if [[ -z "${BIODESK_NOTARY_PROFILE:-}" ]]; then
        echo "BIODESK_NOTARY_PROFILE is required for a notarized release." >&2
        exit 1
    fi
    codesign --force --options runtime --timestamp --sign "$BIODESK_DEVELOPER_ID" "$app"
    codesign --verify --strict --deep "$app"
    ditto -c -k --keepParent "$app" "$stage/notary.zip"
    xcrun notarytool submit "$stage/notary.zip" --keychain-profile "$BIODESK_NOTARY_PROFILE" --wait
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
    spctl --assess --type execute "$app"
    status="Developer ID signed and notarized."
    suffix=""
else
    if [[ -n "${BIODESK_NOTARY_PROFILE:-}" ]]; then
        echo "BIODESK_DEVELOPER_ID is required when using a notary profile." >&2
        exit 1
    fi
    codesign --force --sign - "$app"
    status="Ad hoc signed and unnotarized. Gatekeeper may block the app on another Mac."
    suffix="-preview"
    if [[ "${BIODESK_RELEASE:-0}" == 1 ]]; then suffix=""; fi
fi
codesign --verify --strict --deep "$app"
cp "$repo/release/START-HERE-macOS.txt" "$stage/portable/"
printf 'Paperase %s | macOS universal\n%s\n' "$version" "$status" > "$stage/portable/BUILD-STATUS.txt"
asset="$out/Paperase-macOS-universal-$version$suffix.zip"
ditto -c -k --norsrc "$stage/portable" "$stage/release.zip"
unzip -tq "$stage/release.zip"
mv -f "$stage/release.zip" "$asset"
printf 'Built %s\n' "$asset"
