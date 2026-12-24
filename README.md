# Pop

A lightweight, local-only macOS menu bar utility focused on five everyday tools.

## Features

1. **VPN Switches** — Quickly connect and disconnect macOS-configured VPN profiles directly from the menu bar.
2. **Keep Awake & Closed-Lid Mode** — Prevent Mac sleep for a fixed duration or indefinitely, with optional display-stay-on and helper-free closed-lid mode (`pmset disablesleep` via a narrowly scoped one-time `/etc/sudoers.d/pop-pmset` rule that can be revoked in Settings).
3. **Keyboard Lock** — Temporarily lock keyboard input for cleaning, with timed or indefinite duration and multiple escape paths (including holding **Esc + Shift** for 5 seconds).
4. **To-Do List** — Quick tasks with notes, priority pinning, and local reminder notifications.
5. **Torrents** — Magnet links and `.torrent` files with per-file selection, pause/resume, and removal, powered by a bundled loopback-only `rqbit` engine with zero external telemetry or update servers.

## Build & Install

Requires macOS 14.0+, Swift 5.9+ (Xcode or Command Line Tools), and Rust (`rustup`) to compile the bundled `rqbit` binary.

```sh
# 1. Build the patched rqbit torrent engine (cached in engine/rqbit/bin/rqbit)
./scripts/build-rqbit.sh

# 2. Build and ad-hoc sign dist/Pop.app
./scripts/build-app.sh

# Optional: install directly to /Applications/Pop.app
./scripts/build-app.sh --install
```

See [docs/development.md](docs/development.md) for Swift Testing commands and offscreen `--snapshot` rendering.

## Permissions

Pop requests permissions only when you use the feature that needs them:

- **Accessibility** — Required by Keyboard Lock to intercept keystrokes.
- **Administrator privilege (one-time)** — Required only if you enable closed-lid mode, which installs `/etc/sudoers.d/pop-pmset` scoped strictly to `/usr/bin/pmset disablesleep 0|1` (revocable in **Settings → Permissions**).
- **Notifications** — Optional, for to-do reminders and completed torrent alerts.
- **Downloads Folder** — Default destination for torrent downloads.

## Credits & Licenses

- **Pop** is a fork of [Hop](https://github.com/antonyshakirov/hop) by Anton Shakirov, licensed under the [MIT License](LICENSE).
- Bundled torrent engine: [rqbit](https://github.com/ikatson/rqbit) (v9.0.1 with local selective-storage patch), licensed under the [Apache License 2.0](docs/third-party/rqbit-LICENSE.txt). See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
