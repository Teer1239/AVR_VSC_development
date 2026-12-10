#!/usr/bin/env bash
# Download and install Microchip MPLAB XC32 into /opt/microchip/xc32/v<version>.
# The work is done by scripts/install-xc.sh.
#
# Usage:  bash scripts/install-xc32.sh [version]       (default: $XC32_VERSION or 6.00)
# Env:    XC32_ACCEPT_LICENSE=yes  accept Microchip's license without the prompt
#         XC32_URL=<url>           installer to use instead of the standard download link
set -euo pipefail
exec bash "$(dirname "$0")/install-xc.sh" xc32 "$@"
