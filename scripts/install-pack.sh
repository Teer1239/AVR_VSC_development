#!/usr/bin/env bash
# Download and install a CMSIS software pack (Microchip Device Family Pack or ARM.CMSIS)
# into /opt/microchip/packs/<Vendor>/<Name>/<version>, the same layout MPLAB X uses.
#
# SAM / PIC32C builds need two packs: the Device Family Pack (DFP: device headers,
# linker scripts, startup code) and ARM.CMSIS (Cortex-M core headers).
# scripts/configure.sh calls this for you when a pack is missing.
#
# Usage:   bash scripts/install-pack.sh <Vendor.Name> <version>
# Example: bash scripts/install-pack.sh Microchip.SAMD21_DFP 3.6.144
#          bash scripts/install-pack.sh ARM.CMSIS 5.8.0
# Env:     PACK_URL=<url>   pack file (.atpack/.pack, a zip) to use instead of the download
#
# Sources, tried in order: Microchip's pack server (DFPs) or ARM's (CMSIS), then
# Microchip's GitHub mirror github.com/Microchip-MPLAB-Harmony/dev_packs (one version
# per pack, fetched with git).
set -euo pipefail

die() { echo "ERROR: $*" >&2; exit 1; }

PACK="${1:?usage: install-pack.sh <Vendor.Name> <version>}"
VERSION="${2:?usage: install-pack.sh <Vendor.Name> <version>}"
VENDOR="${PACK%%.*}"
NAME="${PACK#*.}"
[ "$VENDOR" != "$PACK" ] || die "pack must be <Vendor>.<Name>, e.g. Microchip.SAMD21_DFP"
PACKS="${PACKS_DIR:-/opt/microchip/packs}"
DEST="$PACKS/$VENDOR/$NAME/$VERSION"
SUDO=""; [ "$(id -u)" -eq 0 ] || [ -w "$(dirname "$PACKS")" ] || SUDO="sudo"

if [ -f "$DEST/$VENDOR.$NAME.pdsc" ]; then
    echo "$PACK $VERSION is already installed in $DEST."
    exit 0
fi

case "$VENDOR" in
    Microchip) URLS="https://packs.download.microchip.com/$PACK.$VERSION.atpack https://packs.download.microchip.com/$PACK.$VERSION.pack"
               GIT_PATH="Microchip/$NAME/$VERSION" ;;
    ARM)       URLS="https://www.keil.com/pack/$PACK.$VERSION.pack https://github.com/ARM-software/CMSIS_5/releases/download/$VERSION/$PACK.$VERSION.pack"
               GIT_PATH="arm/$NAME/$VERSION" ;;
    *)         URLS=""; GIT_PATH="" ;;
esac
[ -z "${PACK_URL:-}" ] || URLS="$PACK_URL"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/pack"

got=no
for url in $URLS; do
    echo "Downloading $url"
    if curl -fsSL --retry 2 -o "$tmp/pack.zip" "$url" \
        && python3 -I -m zipfile -e "$tmp/pack.zip" "$tmp/pack"; then
        got=yes
        break
    fi
done

if [ "$got" = no ] && [ -n "$GIT_PATH" ]; then
    echo "Trying Microchip's GitHub mirror (dev_packs) for $GIT_PATH"
    repo="$tmp/dev_packs"
    if git clone -q --depth 1 --filter=blob:none --sparse \
            https://github.com/Microchip-MPLAB-Harmony/dev_packs "$repo" \
        && git -C "$repo" sparse-checkout set "$GIT_PATH" \
        && [ -f "$repo/$GIT_PATH/$VENDOR.$NAME.pdsc" ]; then
        rm -rf "$tmp/pack"
        mv "$repo/$GIT_PATH" "$tmp/pack"
        got=yes
    else
        echo "The mirror does not have $PACK $VERSION."
    fi
fi

[ "$got" = yes ] || die "could not download $PACK $VERSION. Download it from https://packs.download.microchip.com (or keil.arm.com/packs) and run: PACK_URL=file:///path/to/$PACK.$VERSION.atpack bash scripts/install-pack.sh $PACK $VERSION"
[ -f "$tmp/pack/$VENDOR.$NAME.pdsc" ] || die "the download does not look like the $PACK pack (no $VENDOR.$NAME.pdsc)."

$SUDO mkdir -p "$(dirname "$DEST")"
$SUDO rm -rf "$DEST"
$SUDO cp -r "$tmp/pack" "$DEST"
$SUDO chmod -R a+rX "$DEST"
echo "$PACK $VERSION ready: $DEST"
