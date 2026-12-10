#!/usr/bin/env bash
# Download and install a Microchip MPLAB XC compiler into /opt/microchip/<xc>/v<version>.
#
#   xc8    8-bit AVR (and PIC), binary xc8-cc
#   xc32   32-bit SAM / PIC32C (Arm Cortex-M) and PIC32M (MIPS), binary xc32-gcc
#
# /opt/microchip is a Docker volume (see .devcontainer/devcontainer.json), so the
# compiler survives container rebuilds but is never part of the image: the XC
# compilers are proprietary and may not be redistributed.
#
# Usage:  bash scripts/install-xc.sh <xc8|xc32> [version]
# Env:    XC8_ACCEPT_LICENSE=yes / XC32_ACCEPT_LICENSE=yes  accept the license without the prompt
#         XC8_URL / XC32_URL=<url>    installer to use instead of the standard download link
#         XC_INSTALLER_ARGS="..."     replace the installer's unattended-mode options
set -euo pipefail

die() { echo "ERROR: $*" >&2; exit 1; }

XC="${1:-}"
case "$XC" in
    xc8)  DEFAULT_VERSION="3.10"; BIN="xc8-cc" ;;
    xc32) DEFAULT_VERSION="6.00"; BIN="xc32-gcc" ;;
    *)    die "usage: install-xc.sh <xc8|xc32> [version]" ;;
esac
UPPER="$(echo "$XC" | tr 'a-z' 'A-Z')"
VERSION_VAR="${UPPER}_VERSION"; URL_VAR="${UPPER}_URL"; ACCEPT_VAR="${UPPER}_ACCEPT_LICENSE"

VERSION="${2:-${!VERSION_VAR:-$DEFAULT_VERSION}}"
BASE="/opt/microchip/$XC"
PREFIX="$BASE/v$VERSION"
URL="${!URL_VAR:-https://ww1.microchip.com/downloads/aemDocuments/documents/DEV/ProductDocuments/SoftwareTools/${XC}-v${VERSION}-full-install-linux-x64-installer.run}"
SUDO=""; [ "$(id -u)" -eq 0 ] || SUDO="sudo"

if [ -x "$PREFIX/bin/$BIN" ]; then
    echo "$UPPER v$VERSION is already installed in $PREFIX."
else
    cat <<MSG

MPLAB $UPPER v$VERSION is proprietary software from Microchip Technology Inc.
Installing it means you accept Microchip's license agreement for MPLAB XC compilers
(the installer contains the full text; see also https://www.microchip.com/$XC).
It installs without a license key. Code you compile with it may be used in your
products. Details: docs/LICENSES.md.

MSG
    if [ "${!ACCEPT_VAR:-}" != "yes" ]; then
        [ -t 0 ] || die "run this in a terminal, or set $ACCEPT_VAR=yes to accept the license."
        read -r -p "Type 'yes' to accept the license and install: " answer
        [ "$answer" = "yes" ] || die "license not accepted; nothing installed."
    fi

    # The installer is kept in the volume until the install succeeds, so a retry
    # does not download it again.
    CACHE="/opt/microchip/downloads"
    run="$CACHE/${XC}-v${VERSION}-installer.run"
    $SUDO mkdir -p "$CACHE"
    if [ -s "$run" ] && [ -z "${!URL_VAR:-}" ]; then
        echo "Using the installer downloaded earlier: $run"
    else
        echo "Downloading $URL"
        $SUDO curl -fL --retry 3 -o "$run.part" "$URL" \
            || die "download failed. Get the Linux installer for $UPPER v$VERSION from https://www.microchip.com/$XC and run: $URL_VAR=file:///path/to/installer.run bash scripts/install-xc.sh $XC $VERSION"
        $SUDO mv "$run.part" "$run"
    fi
    $SUDO chmod +x "$run"

    # Options differ between installer versions (XC32 v6 dropped --netservername;
    # --ModifyAll 0 keeps it from changing the system PATH, the Makefile finds it),
    # so pass only the ones this installer lists in --help.
    if [ -n "${XC_INSTALLER_ARGS:-}" ]; then
        read -r -a args <<<"$XC_INSTALLER_ARGS"
    else
        help="$($SUDO "$run" --help 2>&1 || true)"
        offers() { printf '%s\n' "$help" | grep -q -- "$1"; }
        args=(--mode unattended)
        offers --unattendedmodeui && args+=(--unattendedmodeui none)
        offers --netservername    && args+=(--netservername localhost)
        offers --LicenseType      && args+=(--LicenseType FreeMode)
        offers --ModifyAll        && args+=(--ModifyAll 0)
    fi

    echo "Installing into $PREFIX (this takes a few minutes)..."
    echo "Installer options: ${args[*]} --prefix $PREFIX"
    $SUDO mkdir -p "$BASE"
    $SUDO "$run" "${args[@]}" --prefix "$PREFIX" \
        || die "the $UPPER installer failed (see output above). Its options: $run --help. Set XC_INSTALLER_ARGS to override them; the download is kept in $CACHE."
    [ -x "$PREFIX/bin/$BIN" ] || die "installer finished, but $PREFIX/bin/$BIN is missing."
    $SUDO rm -f "$run"
fi

# Stable path used by the Makefile and configure.sh, whatever the version.
$SUDO ln -sfn "v$VERSION" "$BASE/current"
"$BASE/current/bin/$BIN" --version 2>&1 | head -n 3 || true
echo "$UPPER ready: $BASE/current/bin/$BIN"
