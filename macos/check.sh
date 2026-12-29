#!/bin/bash
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="${BIODESK_BUILD_DIR:-$PROJECT_DIR/.build-local}"
SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"
mkdir -p "$BUILD_DIR/cache"
mkdir -p "$BUILD_DIR/Resources"
cp "$PROJECT_DIR/Sources/BioDesk/Resources/digest-instructions.txt" "$BUILD_DIR/Resources/digest-instructions.txt"
cp "$PROJECT_DIR/Sources/BioDesk/Resources/digest-schema.json" "$BUILD_DIR/Resources/digest-schema.json"
cp "$PROJECT_DIR/Sources/BioDesk/Resources/digest-style-schema.json" "$BUILD_DIR/Resources/digest-style-schema.json"
cp "$PROJECT_DIR/Sources/BioDesk/Resources/digest-translation-schema.json" "$BUILD_DIR/Resources/digest-translation-schema.json"
cp "$PROJECT_DIR/Sources/BioDesk/Resources/field-glossary.json" "$BUILD_DIR/Resources/field-glossary.json"
for localization in "$PROJECT_DIR"/Sources/BioDesk/Resources/*.lproj; do
    ditto "$localization" "$BUILD_DIR/Resources/${localization##*/}"
done
source_files=()
for source in "$PROJECT_DIR"/Sources/BioDesk/*.swift; do
    case "${source##*/}" in BioDeskApp.swift|ContentView.swift|AdaptivePaperReadingView.swift) continue ;; esac
    source_files+=("$source")
done
swiftc -parse-as-library -module-cache-path "$BUILD_DIR/cache" -sdk "$SDK_PATH" "${source_files[@]}" \
    "$PROJECT_DIR/Checks/SmokeTests.swift" -o "$BUILD_DIR/SmokeTests"
"$BUILD_DIR/SmokeTests"

# Compile the complete native application, including SwiftUI reader controls.
xcrun swiftc -parse-as-library -module-cache-path "$BUILD_DIR/cache" -sdk "$SDK_PATH" \
    "$PROJECT_DIR"/Sources/BioDesk/*.swift -o "$BUILD_DIR/BioDesk-check"
