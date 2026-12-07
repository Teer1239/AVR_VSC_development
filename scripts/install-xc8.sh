#!/usr/bin/env bash
# Download and install Microchip MPLAB XC8 into /opt/microchip/xc8/v<version>.
#
# /opt/microchip is a Docker volume (see .devcontainer/devcontainer.json), so XC8
# survives container rebuilds but is never part of the image: XC8 is proprietary
# and may not be redistributed. The compiler runs in Free mode (no license key).
#
# Usage:  bash scripts/install-xc8.sh [version]        (default: $XC8_VERSION or 3.10)
# Env:    XC8_ACCEPT_LICENSE=yes   accept Microchip's license without the prompt
#         XC8_URL=<url>            installer to use instead of the standard download link
set -euo pipefail

VERSION="${1:-${XC8_VERSION:-3.10}}"
BASE="/opt/microchip/xc8"
PREFIX="$BASE/v$VERSION"
URL="${XC8_URL:-https://ww1.microchip.com/downloads/aemDocuments/documents/DEV/ProductDocuments/SoftwareTools/xc8-v${VERSION}-full-install-linux-x64-installer.run}"

die() { echo "ERROR: $*" >&2; exit 1; }
SUDO=""; [ "$(id -u)" -eq 0 ] || SUDO="sudo"

if [ -x "$PREFIX/bin/xc8-cc" ]; then
    echo "XC8 v$VERSION is already installed in $PREFIX."
else
    cat <<MSG

MPLAB XC8 v$VERSION is proprietary software from Microchip Technology Inc.
Installing it means you accept Microchip's license agreement for MPLAB XC compilers
(the installer contains the full text; see also https://www.microchip.com/xc8).
It will run in Free mode: all devices supported, lower optimization than PRO.
Code you compile with it may be used in your products.

MSG
    if [ "${XC8_ACCEPT_LICENSE:-}" != "yes" ]; then
        [ -t 0 ] || die "run this in a terminal, or set XC8_ACCEPT_LICENSE=yes to accept the license."
        read -r -p "Type 'yes' to accept the license and install: " answer
        [ "$answer" = "yes" ] || die "license not accepted; nothing installed."
    fi

    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    echo "Downloading $URL"
    curl -fL --retry 3 -o "$tmp/xc8.run" "$URL" \
        || die "download failed. Get the Linux installer for XC8 v$VERSION from https://www.microchip.com/xc8 and run: XC8_URL=file:///path/to/installer.run bash scripts/install-xc8.sh $VERSION"
    chmod +x "$tmp/xc8.run"

    echo "Installing into $PREFIX (this takes a minute)..."
    $SUDO mkdir -p "$BASE"
    $SUDO "$tmp/xc8.run" --mode unattended --unattendedmodeui none \
        --netservername localhost --LicenseType FreeMode --prefix "$PREFIX" \
        || die "the XC8 installer failed (see output above)."
    [ -x "$PREFIX/bin/xc8-cc" ] || die "installer finished, but $PREFIX/bin/xc8-cc is missing."
fi

# Stable path used by the Makefile and configure.sh, whatever the version.
$SUDO ln -sfn "v$VERSION" "$BASE/current"
"$BASE/current/bin/xc8-cc" --version 2>&1 | head -n 3 || true
echo "XC8 ready: $BASE/current/bin/xc8-cc"
