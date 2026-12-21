#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

TMP="$(mktemp -d)"
swiftc Sources/DropBar/Views/Logo.swift Scripts/icon/main.swift -o "$TMP/make-icon"
"$TMP/make-icon"
rm -rf "$TMP"