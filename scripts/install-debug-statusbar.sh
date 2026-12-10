#!/usr/bin/env bash
set -euo pipefail

# Runs from postCreateCommand: a missing tool only skips the button, it must not
# stop the container setup. Run the script again by hand once the tool is there.
if ! command -v npm >/dev/null 2>&1; then
    echo "WARNING: npm is missing, so the Debug status bar button is not installed." >&2
    echo "Rebuild the dev container (the image installs npm), then run: bash scripts/install-debug-statusbar.sh" >&2
    exit 0
fi

if ! command -v code >/dev/null 2>&1; then
    echo "WARNING: the VS Code CLI is unavailable, so the Debug status bar button is not installed." >&2
    echo "Run this script from a VS Code terminal in the dev container: bash scripts/install-debug-statusbar.sh" >&2
    exit 0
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
