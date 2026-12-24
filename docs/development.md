# Pop Development Guide

## Requirements

- macOS 14.0+ (Apple Silicon or Intel)
- Swift 5.9+ / Xcode Command Line Tools
- Rust (`rustup`, toolchain pinned in `engine/rqbit/source.json`) for building the bundled `rqbit` torrent engine

## Building and Testing

### Command Line Tools on macOS 27.x (without Xcode.app)

If the default CLT SDK omits `SwiftUIMacros`, point `SDKROOT` at `MacOSX26.5.sdk`:

```sh
SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk \
CLANG_MODULE_CACHE_PATH=/tmp/pop-cache/clang \
SWIFTPM_MODULECACHE_OVERRIDE=/tmp/pop-cache/swift \
  swift build --build-system native --disable-sandbox
```

Run the Swift Testing suite (`PopCoreTests` + `PopUITests`, serialized because UI tests share `NSApplication` and `UserDefaults`):

```sh
SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk \
CLANG_MODULE_CACHE_PATH=/tmp/pop-cache/clang \
SWIFTPM_MODULECACHE_OVERRIDE=/tmp/pop-cache/swift \
  swift test --build-system native --disable-sandbox \
  --enable-swift-testing --disable-xctest --no-parallel \
  -Xswiftc -F -Xswiftc /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -F -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks
```

## Building the Torrent Engine (`rqbit`)

Pop bundles a patched build of [rqbit](https://github.com/ikatson/rqbit) (pinned in `engine/rqbit/source.json` with `engine/rqbit/selective-storage.patch`):

```sh
./scripts/build-rqbit.sh
```

The resulting binary is placed at `engine/rqbit/bin/rqbit` (gitignored). Debug runs resolve it automatically via `POP_RQBIT_BINARY` or `engine/rqbit/bin/rqbit`; release bundles load only `Pop.app/Contents/Helpers/rqbit`.

## Building `Pop.app`

```sh
./scripts/build-app.sh            # release build → dist/Pop.app
./scripts/build-app.sh --debug    # fast debug build → dist/Pop.app
./scripts/build-app.sh --install  # build and copy to /Applications/Pop.app
```

`build-app.sh` ad-hoc signs `Contents/Helpers/rqbit` and `Pop.app` with Hardened Runtime and `scripts/Pop.entitlements`, then verifies with `codesign --verify --deep --strict`.

## Offscreen UI Snapshots

Debug builds include a `--snapshot` hook for rendering light/dark screenshots without Screen Recording permission:

```sh
.build/debug/Pop --snapshot /tmp/pop-dark.png --theme dark --demo
.build/debug/Pop --snapshot /tmp/pop-light.png --theme light --demo
.build/debug/Pop --snapshot /tmp/pop-settings.png --theme dark --window-settings
```

## Local State and Isolation

- Bundle ID: `local.pop.app`
- Application Support: `~/Library/Application Support/local.pop.app`
- Closed-lid sudoers rule: `/etc/sudoers.d/pop-pmset` (removable from **Settings → Permissions**)
- Pop never reads or modifies Hop's preferences, data directory, or helpers.
