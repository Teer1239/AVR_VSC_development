#!/usr/bin/env bash
set -euo pipefail

if ! command -v npm >/dev/null 2>&1; then
    echo "npm is required to package the AVR Debug status bar extension." >&2
    exit 1
fi

if ! command -v code >/dev/null 2>&1; then
    echo "The VS Code CLI is unavailable; run this script from the dev container." >&2
    exit 1
fi

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
extension_dir="$repo_root/.vscode/avr-debug-statusbar"
temp_dir="$(mktemp -d)"
trap 'rm -rf "$temp_dir"' EXIT

(
    cd "$extension_dir"
    npm exec --yes --package node@20 --package @vscode/vsce -- \
        vsce package --no-dependencies --out "$temp_dir/avr-debug-statusbar.vsix"
)

code --install-extension "$temp_dir/avr-debug-statusbar.vsix" --force
