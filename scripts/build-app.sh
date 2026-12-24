#!/bin/zsh
# Builds and ad-hoc signs dist/Pop.app for local macOS use (host architecture).
#
# Usage:
#   ./scripts/build-app.sh              — release build into dist/Pop.app
#   ./scripts/build-app.sh --debug      — debug build into dist/Pop.app
#   ./scripts/build-app.sh --install    — build and install into /Applications/Pop.app
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIGURATION="release"
INSTALL=0
for arg in "$@"; do
    case "$arg" in
        --debug) CONFIGURATION="debug" ;;
        --release) CONFIGURATION="release" ;;
        --install) INSTALL=1 ;;
        *) echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
done

# Resolve an SDK that ships SwiftUIMacros when running on CLT-only hosts where
# macOS 27.x SDK omits SwiftUIMacros.
if [[ -z "${SDKROOT:-}" ]]; then
    if [[ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" && ! -d "/Applications/Xcode.app" ]]; then
        export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
    fi
fi

export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/pop-cache/clang}"
export SWIFTPM_MODULECACHE_OVERRIDE="${SWIFTPM_MODULECACHE_OVERRIDE:-/tmp/pop-cache/swift}"
mkdir -p "$CLANG_MODULE_CACHE_PATH" "$SWIFTPM_MODULECACHE_OVERRIDE"

BUILD_FLAGS=(-c "$CONFIGURATION" --build-system native --disable-sandbox)

echo "Building Pop ($CONFIGURATION)..."
swift build "${BUILD_FLAGS[@]}" --product Pop
BIN_DIR="$(swift build "${BUILD_FLAGS[@]}" --show-bin-path)"
BINARY="$BIN_DIR/Pop"

if [[ ! -x "$BINARY" ]]; then
    echo "error: swift build did not produce $BINARY" >&2
    exit 1
fi

STALE="$(find Sources Package.swift -type f \( -name '*.swift' -o -name Package.swift \) -newer "$BINARY" | head -1 || true)"
if [[ -n "$STALE" ]]; then
    echo "error: $BINARY is older than $STALE — refusing to package a stale build" >&2
    exit 1
fi

# Ensure app icon and document icon exist.
if [[ ! -f assets/AppIcon.icns ]]; then
    ./scripts/make-icon.sh
fi

DOC_ICONS=(DocTorrent)
for icon in "${DOC_ICONS[@]}"; do
    if [[ ! -f "assets/$icon.icns" ]]; then
        ./scripts/make-doc-icons.sh
        break
    fi
done

# Ensure bundled rqbit helper binary exists.
RQBIT_BIN="${POP_RQBIT_BINARY:-engine/rqbit/bin/rqbit}"
if [[ ! -x "$RQBIT_BIN" ]]; then
    if [[ "$RQBIT_BIN" == "engine/rqbit/bin/rqbit" ]]; then
        ./scripts/build-rqbit.sh
    fi
fi
if [[ ! -x "$RQBIT_BIN" ]]; then
    echo "error: missing bundled rqbit binary at $RQBIT_BIN" >&2
    echo "       Run ./scripts/build-rqbit.sh first (or set POP_RQBIT_BINARY)." >&2
    exit 1
fi

OUT_DIR="${POP_BUILD_OUTPUT:-dist}"
APP="$OUT_DIR/Pop.app"
rm -rf "$APP"
mkdir -p \
    "$APP/Contents/MacOS" \
    "$APP/Contents/Resources/locales" \
    "$APP/Contents/Helpers"

cp "$BINARY" "$APP/Contents/MacOS/Pop"
chmod 755 "$APP/Contents/MacOS/Pop"

cp scripts/Info.plist "$APP/Contents/Info.plist"
cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
for icon in "${DOC_ICONS[@]}"; do
    cp "assets/$icon.icns" "$APP/Contents/Resources/$icon.icns"
done

cp Sources/Pop/locales/en.json "$APP/Contents/Resources/locales/en.json"
if [[ -f docs/third-party/rqbit-LICENSE.txt ]]; then
    cp docs/third-party/rqbit-LICENSE.txt "$APP/Contents/Resources/rqbit-LICENSE.txt"
fi

cp "$RQBIT_BIN" "$APP/Contents/Helpers/rqbit"
chmod 755 "$APP/Contents/Helpers/rqbit"

# Ad-hoc sign inner helper first, then the outer app bundle with hardened runtime
# and Pop.entitlements.
echo "Ad-hoc signing $APP..."
codesign --force --options runtime --timestamp=none --sign - "$APP/Contents/Helpers/rqbit"
codesign --force --options runtime --timestamp=none --entitlements scripts/Pop.entitlements --sign - "$APP"
codesign --verify --deep --strict "$APP"
echo "Signed and verified $APP"

if [[ $INSTALL == 1 ]]; then
    DEST="/Applications/Pop.app"
    echo "Installing to $DEST..."
    rm -rf "$DEST"
    ditto "$APP" "$DEST"
    echo "Installed $DEST"
fi
