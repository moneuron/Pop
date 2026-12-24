#!/bin/zsh
# Builds assets/AppIcon.icns directly from scripts/make-icon.swift
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p assets
swift scripts/make-icon.swift --icns assets/AppIcon.icns --style dark
echo "done: assets/AppIcon.icns"
