#!/bin/zsh
# Builds the pinned patched rqbit torrent engine for Pop into engine/rqbit/bin/rqbit.
#
# Usage:
#   ./scripts/build-rqbit.sh           — build if missing or out of date
#   ./scripts/build-rqbit.sh --force   — rebuild even if already built for the pinned commit
set -euo pipefail
cd "$(dirname "$0")/.."

FORCE=0
for arg in "$@"; do
    [[ "$arg" == "--force" ]] && FORCE=1
done

MANIFEST="engine/rqbit/source.json"
OUT_DIR="engine/rqbit/bin"
OUT_BIN="$OUT_DIR/rqbit"
STAMP_FILE=".build/rqbit-built-commit"
SRC_DIR=".build/rqbit-src"
CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$(pwd)/.build/rqbit-target}"

read -r UPSTREAM COMMIT PATCH_SHA TOOLCHAIN < <(python3 - "$MANIFEST" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
print(m["upstream"], m["commit"], m["patch_sha256"], m.get("rust_toolchain", "stable"))
PY
)

TARGET="$(uname -m)-apple-darwin"
[[ "$TARGET" == "arm64-apple-darwin" ]] && TARGET="aarch64-apple-darwin"

STAMP_KEY="${COMMIT}:${PATCH_SHA}:${TARGET}"
if [[ $FORCE == 0 && -x "$OUT_BIN" && -f "$STAMP_FILE" && "$(cat "$STAMP_FILE")" == "$STAMP_KEY" ]]; then
    echo "rqbit already built at pinned commit ${COMMIT:0:12} ($TARGET, $OUT_BIN)"
    exit 0
fi

[[ -d "/opt/homebrew/opt/rustup/bin" ]] && export PATH="/opt/homebrew/opt/rustup/bin:$PATH"
[[ -d "$HOME/.cargo/bin" ]] && export PATH="$HOME/.cargo/bin:$PATH"

if ! command -v cargo >/dev/null 2>&1; then
    echo "error: cargo not found. Install Rust ($TOOLCHAIN) via rustup first." >&2
    exit 1
fi

mkdir -p .build "$OUT_DIR"

# Ensure a clean checkout at the pinned commit before running prepare.py.
if [[ ! -d "$SRC_DIR/.git" ]]; then
    echo "Cloning $UPSTREAM at $COMMIT into $SRC_DIR..."
    git init -q "$SRC_DIR"
    git -C "$SRC_DIR" remote add origin "$UPSTREAM"
    git -C "$SRC_DIR" fetch --depth 1 origin "$COMMIT"
    git -C "$SRC_DIR" checkout -q --detach "$COMMIT"
else
    CURRENT_HEAD="$(git -C "$SRC_DIR" rev-parse HEAD 2>/dev/null || true)"
    if [[ "$CURRENT_HEAD" != "$COMMIT" ]]; then
        git -C "$SRC_DIR" fetch --depth 1 origin "$COMMIT"
    fi
    git -C "$SRC_DIR" reset -q --hard "$COMMIT"
    git -C "$SRC_DIR" clean -q -fdx
fi

echo "Applying pinned selective-storage patch..."
python3 engine/rqbit/prepare.py "$SRC_DIR"

echo "Building rqbit (release, $TARGET, rust-tls, MACOSX_DEPLOYMENT_TARGET=14.0)..."
CARGO_CMD=(cargo)
if command -v rustup >/dev/null 2>&1 && rustup toolchain list | grep -q "^${TOOLCHAIN}"; then
    CARGO_CMD=(cargo "+${TOOLCHAIN}")
fi

(
    cd "$SRC_DIR"
    MACOSX_DEPLOYMENT_TARGET=14.0 \
    CARGO_TARGET_DIR="$CARGO_TARGET_DIR" \
        "${CARGO_CMD[@]}" build --locked --release -p rqbit --no-default-features --features rust-tls --target "$TARGET"
)

BUILT="$CARGO_TARGET_DIR/$TARGET/release/rqbit"
if [[ ! -x "$BUILT" ]]; then
    echo "error: cargo build did not produce $BUILT" >&2
    exit 1
fi

cp "$BUILT" "$OUT_BIN"
chmod 755 "$OUT_BIN"
echo "$STAMP_KEY" > "$STAMP_FILE"
echo "Built $OUT_BIN ($("$OUT_BIN" --version 2>&1 || true))"
