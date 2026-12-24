#!/bin/zsh
# Builds assets/DocTorrent.icns directly from scripts/make-doc-icons.swift
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p assets
swift scripts/make-doc-icons.swift assets
echo "done: assets/DocTorrent.icns"
