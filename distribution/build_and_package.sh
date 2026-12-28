#!/bin/bash

set -euo pipefail

PROJECT_NAME="IFFViewer"
PROJECT_PATH="../${PROJECT_NAME}.xcodeproj"
SCHEME="IFFViewer - Release"
CONFIGURATION="Release"
DERIVED_DATA_PATH="${DERIVED_DATA_PATH:-}"
README_PATH="dmg_assets/README.md"
BACKGROUND_IMAGE="dmg_assets/dmg-background.png"
VOLUME_ICON="dmg_assets/dmg-icon.icns"
MIN_SPACE_MB=1024

usage() {
    echo "Usage: $0 [--project <project_path>] [--scheme <scheme>] [--configuration <config>] [--derived-data <path>]"
    echo
    echo "Optional env vars:"
    echo "  DERIVED_DATA_PATH            Optional DerivedData path for xcodebuild & Sparkle tools"
    echo "  SPARKLE_PUBLIC_KEY           Optional known Sparkle public key (base64) for validation"
    echo "  SPARKLE_PRIVATE_KEY          Optional Sparkle EdDSA private key (base64); when provided, creates and signs ZIP"
    echo "  SPARKLE_PRIVATE_KEY_PATH     Optional path to Sparkle EdDSA private key file"
    exit 1
}

while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --project) PROJECT_PATH="$2"; shift ;;
        --scheme) SCHEME="$2"; shift ;;
        --configuration) CONFIGURATION="$2"; shift ;;
        --derived-data) DERIVED_DATA_PATH="$2"; shift ;;
        -h|--help) usage ;;
        *) usage ;;
    esac
    shift
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ARCHIVE_PATH="${SCRIPT_DIR}/build/${PROJECT_NAME}.xcarchive"
EXPORT_PATH="${SCRIPT_DIR}/build"
APP_PATH="${EXPORT_PATH}/${PROJECT_NAME}.app"
README_PATH="${SCRIPT_DIR}/${README_PATH}"
BACKGROUND_IMAGE="${SCRIPT_DIR}/${BACKGROUND_IMAGE}"
VOLUME_ICON="${SCRIPT_DIR}/${VOLUME_ICON}"
DMG_DIR="${SCRIPT_DIR}/../dist"
DMG_BASE_PATH="${DMG_DIR}/${PROJECT_NAME}.dmg"
if [[ "$PROJECT_PATH" != /* ]]; then
    PROJECT_PATH="${SCRIPT_DIR}/${PROJECT_PATH}"
fi

for file in "$PROJECT_PATH" "$README_PATH" "$BACKGROUND_IMAGE" "$VOLUME_ICON" "$SCRIPT_DIR/gendmg.sh"; do
    if [ ! -e "$file" ]; then
        echo "Error: File not found at $file"
        exit 1
    fi
done

mkdir -p "$DMG_DIR"

AVAILABLE_SPACE=$(df -Pk "$DMG_DIR" | awk 'END { print int($4 / 1024) }')
if [ "$AVAILABLE_SPACE" -lt "$MIN_SPACE_MB" ]; then
    echo "Error: Insufficient disk space. Need $MIN_SPACE_MB MB, got ${AVAILABLE_SPACE} MB."
    exit 1
fi

echo "Cleaning build directory..."
rm -rf "$EXPORT_PATH"
mkdir -p "$EXPORT_PATH"

ARCHIVE_ARGS=(
    archive
    -project "$PROJECT_PATH"
    -scheme "$SCHEME"
    -configuration "$CONFIGURATION"
    -destination "generic/platform=macOS"
    -archivePath "$ARCHIVE_PATH"
    ARCHS="arm64 x86_64"
    ONLY_ACTIVE_ARCH=NO
    CODE_SIGN_IDENTITY="${CODE_SIGN_IDENTITY:-}"
    CODE_SIGNING_REQUIRED="${CODE_SIGNING_REQUIRED:-NO}"
    CODE_SIGNING_ALLOWED="${CODE_SIGNING_ALLOWED:-NO}"
    DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM:-}"
    -skipPackagePluginValidation
    -skipMacroValidation
)
if [[ -n "$DERIVED_DATA_PATH" ]]; then
    ARCHIVE_ARGS+=(-derivedDataPath "$DERIVED_DATA_PATH")
fi

echo "Archiving $SCHEME (Universal arm64 + x86_64)..."
xcodebuild "${ARCHIVE_ARGS[@]}"

echo "Copying .app from archive..."
cp -R "$ARCHIVE_PATH/Products/Applications/${PROJECT_NAME}.app" "$APP_PATH"

if [ ! -d "$APP_PATH" ]; then
    echo "Error: Exported app not found at $APP_PATH"
    exit 1
fi

for executable in \
    "$APP_PATH/Contents/MacOS/$PROJECT_NAME" \
    "$APP_PATH/Contents/PlugIns/IFFPreviewExtension.appex/Contents/MacOS/IFFPreviewExtension" \
    "$APP_PATH/Contents/PlugIns/IFFThumbnailExtension.appex/Contents/MacOS/IFFThumbnailExtension"; do
    if [ ! -f "$executable" ]; then
        echo "Error: Expected binary not found at $executable"
        exit 1
    fi
    ARCHITECTURES="$(lipo -archs "$executable")"
    echo "Verified architectures for $(basename "$executable"): $ARCHITECTURES"
    if [[ "$ARCHITECTURES" != *arm64* || "$ARCHITECTURES" != *x86_64* ]]; then
        echo "Error: Expected a universal binary (arm64 + x86_64), got '$ARCHITECTURES' for $executable"
        exit 1
    fi
done

echo "Creating DMG with gendmg.sh..."
bash "$SCRIPT_DIR/gendmg.sh" \
    --readme "$README_PATH" \
    --app "$APP_PATH" \
    --dmg "$DMG_BASE_PATH" \
    --background "$BACKGROUND_IMAGE" \
    --volicon "$VOLUME_ICON"

SPARKLE_KEY_CONTENTS="${SPARKLE_PRIVATE_KEY:-}"
if [[ -z "$SPARKLE_KEY_CONTENTS" && -n "${SPARKLE_PRIVATE_KEY_PATH:-}" ]]; then
    if [[ ! -f "$SPARKLE_PRIVATE_KEY_PATH" ]]; then
        echo "Error: SPARKLE_PRIVATE_KEY_PATH not found: $SPARKLE_PRIVATE_KEY_PATH"
        exit 1
    fi
    SPARKLE_KEY_CONTENTS="$(<"$SPARKLE_PRIVATE_KEY_PATH")"
fi

if [[ -n "$SPARKLE_KEY_CONTENTS" ]]; then
    INFO_PLIST_PATH="${APP_PATH}/Contents/Info.plist"
    VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$INFO_PLIST_PATH")
    BUILD_NUMBER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$INFO_PLIST_PATH")
    ZIP_NAME="${PROJECT_NAME}-${VERSION}_${BUILD_NUMBER}.zip"
    ZIP_PATH="${DMG_DIR}/${ZIP_NAME}"

    if /usr/libexec/PlistBuddy -c "Print :SUPublicEDKey" "$INFO_PLIST_PATH" >/dev/null 2>&1; then
        APP_PUB=$(/usr/libexec/PlistBuddy -c "Print :SUPublicEDKey" "$INFO_PLIST_PATH")
        if [[ -n "${SPARKLE_PUBLIC_KEY:-}" && "$APP_PUB" != "$SPARKLE_PUBLIC_KEY" ]]; then
            echo "Error: SUPublicEDKey does not match SPARKLE_PUBLIC_KEY"
            exit 1
        fi
        DERIVED_PUB=$(SPARKLE_KEY_CONTENTS="$SPARKLE_KEY_CONTENTS" /usr/bin/swift - <<'SWIFT'
import CryptoKit
import Foundation
let environment = ProcessInfo.processInfo.environment
guard let encoded = environment["SPARKLE_KEY_CONTENTS"],
      let data = Data(base64Encoded: encoded) else { exit(2) }
let seed: Data
switch data.count {
case 32: seed = data
case 64: seed = data.prefix(32)
default: exit(3)
}
let key = try Curve25519.Signing.PrivateKey(rawRepresentation: seed)
print(key.publicKey.rawRepresentation.base64EncodedString())
SWIFT
)
        if [[ "$APP_PUB" != "$DERIVED_PUB" ]]; then
            echo "Error: SUPublicEDKey does not match the provided private key"
            exit 1
        fi
    fi

    echo "Creating ZIP for Sparkle..."
    /usr/bin/ditto -c -k --sequesterRsrc --keepParent "$APP_PATH" "$ZIP_PATH"

    find_sparkle_bin_dir() {
        local candidate=""
        if [[ -n "$DERIVED_DATA_PATH" ]]; then
            candidate="${DERIVED_DATA_PATH}/SourcePackages/artifacts/sparkle/Sparkle/bin"
            if [[ -x "${candidate}/sign_update" ]]; then
                echo "$candidate"
                return 0
            fi
        fi

        local settings_args=(-project "$PROJECT_PATH" -scheme "$SCHEME" -showBuildSettings -json)
        if [[ -n "$DERIVED_DATA_PATH" ]]; then
            settings_args+=(-derivedDataPath "$DERIVED_DATA_PATH")
        fi
        local objroot
        objroot=$(xcodebuild "${settings_args[@]}" | sed -n 's/.*"OBJROOT" : "\([^"]*\)".*/\1/p' | head -1)
        if [[ -n "$objroot" ]]; then
            local dd_root
            dd_root=$(dirname "$(dirname "$objroot")")
            candidate="${dd_root}/SourcePackages/artifacts/sparkle/Sparkle/bin"
            if [[ -x "${candidate}/sign_update" ]]; then
                echo "$candidate"
                return 0
            fi
        fi

        local match
        for match in "${HOME}/Library/Developer/Xcode/DerivedData/${PROJECT_NAME}"-*/SourcePackages/artifacts/sparkle/Sparkle/bin; do
            if [[ -x "${match}/sign_update" ]]; then
                echo "$match"
                return 0
            fi
        done

        return 1
    }

    SPARKLE_BIN_DIR=$(find_sparkle_bin_dir || true)
    if [[ -z "$SPARKLE_BIN_DIR" ]]; then
        echo "Error: Could not locate Sparkle bin directory containing sign_update."
        exit 1
    fi
    SIGN_UPDATE_TOOL="${SPARKLE_BIN_DIR}/sign_update"

    RAW_SIG_OUT=$(printf '%s' "$SPARKLE_KEY_CONTENTS" | "$SIGN_UPDATE_TOOL" --ed-key-file - "$ZIP_PATH")
    SIGNATURE=$(sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p' <<< "$RAW_SIG_OUT")
    SIGNATURE="${SIGNATURE:-$RAW_SIG_OUT}"
    SIGNATURE=$(tr -d '\r\n' <<< "$SIGNATURE")
    if [[ -z "$SIGNATURE" ]]; then
        echo "Error: sign_update returned no signature"
        exit 1
    fi
    echo "Created signed Sparkle ZIP: ${ZIP_PATH}"
    echo "Sparkle EdDSA signature: ${SIGNATURE}"
fi

echo "Build and packaging complete."
