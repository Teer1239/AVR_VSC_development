#!/usr/bin/env bash
# Download and install Microchip MPLAB XC8 into /opt/microchip/xc8/v<version>.
# Kept for existing tasks and habits; the work is done by scripts/install-xc.sh.
#
# Usage:  bash scripts/install-xc8.sh [version]        (default: $XC8_VERSION or 3.10)
# Env:    XC8_ACCEPT_LICENSE=yes   accept Microchip's license without the prompt
#         XC8_URL=<url>            installer to use instead of the standard download link
set -euo pipefail
exec bash "$(dirname "$0")/install-xc.sh" xc8 "$@"
