#!/usr/bin/env bash
# Configure the project for a 32-bit Microchip SAM (Arm Cortex-M) device.
# Called by scripts/configure.sh when the MCU name starts with "atsam"/"sam".
#
# Usage: scripts/configure-sam.sh <device> [gcc|xc32] [f_cpu_hz] [auto|swd] [atmelice]
#   device: e.g. samd21g18a (the "at" prefix is optional)
#
# What it does:
#   1. Looks up the family: Device Family Pack (DFP) and version, Cortex-M core,
#      FPU and OpenOCD target script.
#   2. Installs the DFP and ARM.CMSIS packs into /opt/microchip/packs if missing.
#   3. Checks that the chosen compiler has support files for the device in the DFP,
#      and offers to install MPLAB XC32 when it is picked but missing.
#   4. Writes project.mk and .vscode/c_cpp_properties.json.
set -euo pipefail

DEVICE="$(echo "${1:?usage: configure-sam.sh <device> [gcc|xc32] [f_cpu] [interface] [probe]}" | tr 'A-Z' 'a-z' | tr -d ' ')"
DEVICE="${DEVICE#at}"
COMPILER="${2:-gcc}"
F_CPU="${3:-1000000}"
IFACE="${4:-auto}"
PROBE="${5:-atmelice}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PACKS="${PACKS_DIR:-/opt/microchip/packs}"
CMSIS_VERSION="5.8.0"

die() { echo "ERROR: $*" >&2; echo "project.mk was not changed." >&2; exit 1; }

# 1. Family table. DFP versions are ones that are also on Microchip's GitHub mirror
#    (scripts/install-pack.sh falls back to it). RESET_HZ: core clock out of reset.
#    family   DFP          version   core            FPU flags                                OpenOCD target  reset clock
FAMILIES="
samd09    SAMD09_DFP   2.5.147   cortex-m0plus   -                                        at91samdXX.cfg  1000000
samd10    SAMD10_DFP   2.7.81    cortex-m0plus   -                                        at91samdXX.cfg  1000000
samd11    SAMD11_DFP   2.6.76    cortex-m0plus   -                                        at91samdXX.cfg  1000000
samd20    SAMD20_DFP   3.6.112   cortex-m0plus   -                                        at91samdXX.cfg  1000000
samd21    SAMD21_DFP   3.6.144   cortex-m0plus   -                                        at91samdXX.cfg  1000000
samda1    SAMDA1_DFP   2.7.82    cortex-m0plus   -                                        at91samdXX.cfg  1000000
samr21    SAMR21_DFP   2.0.52    cortex-m0plus   -                                        at91samdXX.cfg  1000000
samc20    SAMC20_DFP   3.5.93    cortex-m0plus   -                                        at91samdXX.cfg  4000000
samc21    SAMC21_DFP   3.8.119   cortex-m0plus   -                                        at91samdXX.cfg  4000000
saml21    SAML21_DFP   3.7.217   cortex-m0plus   -                                        at91samdXX.cfg  4000000
saml22    SAML22_DFP   3.7.83    cortex-m0plus   -                                        at91samdXX.cfg  4000000
samd51    SAMD51_DFP   3.7.237   cortex-m4       -mfloat-abi=hard,-mfpu=fpv4-sp-d16       atsame5x.cfg    48000000
same51    SAME51_DFP   3.7.242   cortex-m4       -mfloat-abi=hard,-mfpu=fpv4-sp-d16       atsame5x.cfg    48000000
same53    SAME53_DFP   3.7.228   cortex-m4       -mfloat-abi=hard,-mfpu=fpv4-sp-d16       atsame5x.cfg    48000000
same54    SAME54_DFP   3.8.234   cortex-m4       -mfloat-abi=hard,-mfpu=fpv4-sp-d16       atsame5x.cfg    48000000
same70    SAME70_DFP   4.10.248  cortex-m7       -mfloat-abi=hard,-mfpu=fpv5-d16          atsamv.cfg      12000000
sams70    SAMS70_DFP   4.10.214  cortex-m7       -mfloat-abi=hard,-mfpu=fpv5-d16          atsamv.cfg      12000000
samv70    SAMV70_DFP   4.10.212  cortex-m7       -mfloat-abi=hard,-mfpu=fpv5-d16          atsamv.cfg      12000000
samv71    SAMV71_DFP   4.10.230  cortex-m7       -mfloat-abi=hard,-mfpu=fpv5-d16          atsamv.cfg      12000000
"
row="$(echo "$FAMILIES" | awk -v d="$DEVICE" 'NF == 7 && index(d, $1) == 1 { print; exit }')"
[ -n "$row" ] || die "'at$DEVICE' is not a supported SAM family. Supported: $(echo "$FAMILIES" | awk 'NF == 7 { printf "%s* ", $1 }')"
read -r _ DFP DFP_VERSION CPU FPU OPENOCD_TARGET RESET_HZ <<<"$row"
FPU_FLAGS="$([ "$FPU" = "-" ] || echo "${FPU//,/ }")"
# The DFP's GCC startup code does not switch the FPU on (XC32's does), so GCC builds
# use software floating point. BARR-C asks you to avoid floating point anyway.
FPU_NOTE=""
if [ -n "$FPU_FLAGS" ] && [ "$COMPILER" = gcc ]; then
  FPU_FLAGS="-mfloat-abi=soft"
  FPU_NOTE="FPU unused with gcc (software floating point); XC32 uses it"
fi

# 2. Packs (Device Family Pack + CMSIS core headers)
DFP_ROOT="$PACKS/Microchip/$DFP/$DFP_VERSION"
CMSIS_ROOT="$PACKS/ARM/CMSIS/$CMSIS_VERSION"
[ -f "$DFP_ROOT/Microchip.$DFP.pdsc" ] || bash "$ROOT/scripts/install-pack.sh" "Microchip.$DFP" "$DFP_VERSION" \
  || die "could not install the $DFP pack."
[ -d "$CMSIS_ROOT/CMSIS/Core/Include" ] || bash "$ROOT/scripts/install-pack.sh" ARM.CMSIS "$CMSIS_VERSION" \
  || die "could not install the ARM.CMSIS pack."

# The device header tells us the device folder inside the pack (some packs have
# several, e.g. samd21a, samd21b).
header="$(find "$DFP_ROOT" -path "*/include/$DEVICE.h" -print -quit)"
[ -n "$header" ] || die "'at$DEVICE' is not in $DFP $DFP_VERSION. Check the spelling (e.g. atsamd21g18a, atsame54p20a)."
DFP_DIR="$(dirname "$(dirname "$header")")"
CMSIS_DIR="$CMSIS_ROOT/CMSIS/Core/Include"
DEVICE_UC="$(echo "$DEVICE" | tr 'a-z' 'A-Z')"

# 3. Compiler (XC32 lives in the /opt/microchip volume; offer to install it if missing)
export PATH="$PATH:/opt/microchip/xc32/current/bin"
case "$COMPILER" in
  gcc)
    command -v arm-none-eabi-gcc >/dev/null || die "arm-none-eabi-gcc is missing; rebuild the dev container."
    for f in "gcc/gcc/startup_$DEVICE.c" "gcc/system_$DEVICE.c" "gcc/gcc/${DEVICE}_flash.ld"; do
      [ -f "$DFP_DIR/$f" ] || die "$DFP $DFP_VERSION has no GCC support file $f for at$DEVICE; pick xc32."
    done ;;
  xc32)
    [ -d "$DFP_DIR/xc32/AT$DEVICE_UC" ] || die "$DFP $DFP_VERSION has no XC32 support for AT$DEVICE_UC; pick gcc."
    if ! command -v xc32-gcc >/dev/null; then
      echo "MPLAB XC32 is selected but not installed in this container."
      if [ -t 0 ]; then
        read -r -p "Download and install XC32 now? [y/N] " answer
        case "$answer" in
          y|Y|yes|YES) bash "$ROOT/scripts/install-xc32.sh" || die "XC32 installation failed." ;;
          *) die "XC32 not installed. Run the task 'Install MPLAB XC32' or pick gcc." ;;
        esac
      else
        die "XC32 not installed. Run the task 'Install MPLAB XC32' or: bash scripts/install-xc32.sh"
      fi
      command -v xc32-gcc >/dev/null || die "xc32-gcc still not found after installation."
    fi ;;
  xc8) die "XC8 is for 8-bit AVR; for at$DEVICE pick gcc or xc32" ;;
  *)   die "compiler must be gcc or xc32 for SAM devices" ;;
esac

# 4. Interface and probe: SAM devices are programmed and debugged over SWD.
case "$IFACE" in
  auto|swd) IFACE=swd ;;
  *) die "at$DEVICE is programmed over SWD; pick interface auto or swd, not $IFACE" ;;
esac
[ "$PROBE" = atmelice ] || die "the $PROBE cannot program SAM devices; pick atmelice"

cat > "$ROOT/project.mk" <<MK
# Generated by scripts/configure.sh — run the VS Code task "Configure project" to change.
ARCH       := sam
MCU        := at$DEVICE
F_CPU      := ${F_CPU}UL
COMPILER   := $COMPILER
INTERFACE  := $IFACE
PROBE      := $PROBE
CPU        := $CPU
FPU_FLAGS  := $FPU_FLAGS
DFP        := Microchip.$DFP
DFP_VERSION := $DFP_VERSION
DFP_DIR    := $DFP_DIR
CMSIS_DIR  := $CMSIS_DIR
OPENOCD_TARGET := $OPENOCD_TARGET
MK

flags="\"-mcpu=$CPU\", \"-mthumb\""
for f in $FPU_FLAGS; do flags="$flags, \"$f\""; done
mkdir -p "$ROOT/.vscode"
cat > "$ROOT/.vscode/c_cpp_properties.json" <<JSON
{
  "configurations": [
    {
      "name": "SAM at$DEVICE",
      "compilerPath": "/usr/bin/arm-none-eabi-gcc",
      "compilerArgs": [$flags],
      "compileCommands": "\${workspaceFolder}/compile_commands.json",
      "defines": ["__${DEVICE_UC}__", "F_CPU=${F_CPU}UL"],
      "includePath": ["\${workspaceFolder}/src/**", "$DFP_DIR/include", "$CMSIS_DIR"],
      "cStandard": "gnu11",
      "intelliSenseMode": "gcc-arm"
    }
  ],
  "version": 4
}
JSON

echo
echo "  MCU        at$DEVICE   ($CPU)"
[ -z "$FPU_NOTE" ] || echo "  Note       $FPU_NOTE"
echo "  Compiler   $COMPILER"
echo "  Clock      $F_CPU Hz"
[ "$F_CPU" = "$RESET_HZ" ] || echo "  Note       at$DEVICE starts at $RESET_HZ Hz; set the clock up in your code before relying on F_CPU."
echo "  Packs      Microchip.$DFP $DFP_VERSION, ARM.CMSIS $CMSIS_VERSION"
echo "  Probe      $PROBE over SWD -> OpenOCD target/$OPENOCD_TARGET"
echo "  Debugging  yes (OpenOCD + gdb-multiarch, F5)"
echo
echo "Saved to project.mk. The next Build recompiles everything for the new settings."
