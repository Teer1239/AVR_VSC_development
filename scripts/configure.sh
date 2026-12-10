#!/usr/bin/env bash
# Configure the project for an MCU and write project.mk (read by the Makefile) and
# .vscode/c_cpp_properties.json.
#
#   AVR (8-bit):  picks the programming/debug interface from avrdude's part database
#                 and checks that the compiler (gcc = avr-gcc, or xc8) supports the part.
#   SAM (32-bit): Microchip SAM / PIC32C Arm Cortex-M, e.g. atsamd21g18a. Installs the
#                 Device Family Pack and ARM.CMSIS if missing, checks that the compiler
#                 (gcc = arm-none-eabi-gcc, or xc32) has device support, and picks the
#                 OpenOCD target for flashing and debugging over SWD.
#
# Usage: scripts/configure.sh <mcu> [gcc|xc8|xc32] [f_cpu_hz] [auto|jtag|updi|pdi|tpi|debugwire|isp|swd] [atmelice|avrispmk2]
# Example: scripts/configure.sh atmega640 gcc 16000000 auto atmelice
#          scripts/configure.sh atsamd21g18a xc32 1000000 auto atmelice
#
# Probes:
#   atmelice   Microchip Atmel-ICE: AVR JTAG, UPDI, PDI, TPI, debugWIRE, ISP (debugging
#              via AVaRICE) and SAM SWD (flashing and debugging via OpenOCD)
#   avrispmk2  Olimex AVR-ISP-MK2 (AVRISP mkII compatible): AVR ISP, PDI, TPI; flashing only
set -euo pipefail

MCU="$(echo "${1:?usage: configure.sh <mcu> [gcc|xc8|xc32] [f_cpu] [interface] [probe]}" | tr 'A-Z' 'a-z' | tr -d ' ')"
COMPILER="${2:-gcc}"
F_CPU="${3:-16000000}"
IFACE="${4:-auto}"
PROBE="${5:-atmelice}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

die() { echo "ERROR: $*" >&2; echo "project.mk was not changed." >&2; exit 1; }

case "$MCU" in
  atsam*|sam*) exec bash "$ROOT/scripts/configure-sam.sh" "${MCU#at}" "$COMPILER" "$F_CPU" "$IFACE" "$PROBE" ;;
esac

# 1. Does avr-gcc + avr-libc know the part? (IntelliSense uses avr-gcc in both cases.)
echo '#include <avr/io.h>' | avr-gcc -mmcu="$MCU" -E -x c - >/dev/null 2>&1 \
  || die "'$MCU' is not supported by avr-gcc/avr-libc in this container. Check the spelling (e.g. atmega640, attiny85, avr128da48)."

# 2. Compiler (XC8 lives in the /opt/microchip volume; offer to install it if missing)
export PATH="$PATH:/opt/microchip/xc8/current/bin"
case "$COMPILER" in
  gcc) ;;
  xc8)
    if ! command -v xc8-cc >/dev/null; then
      echo "MPLAB XC8 is selected but not installed in this container."
      if [ -t 0 ]; then
        read -r -p "Download and install XC8 now? [y/N] " answer
        case "$answer" in
          y|Y|yes|YES) bash "$ROOT/scripts/install-xc8.sh" || die "XC8 installation failed." ;;
          *) die "XC8 not installed. Run the task 'Install MPLAB XC8' or pick gcc." ;;
        esac
      else
        die "XC8 not installed. Run the task 'Install MPLAB XC8' or: bash scripts/install-xc8.sh"
      fi
      command -v xc8-cc >/dev/null || die "xc8-cc still not found after installation."
    fi ;;
  xc32) die "XC32 is for 32-bit SAM / PIC32C parts; for $MCU pick gcc or xc8" ;;
  *)   die "compiler must be gcc or xc8" ;;
esac

# 3. Interfaces the chip supports, from avrdude's part database
MODES="$(avrdude -p "$MCU/S" 2>/dev/null | grep -m1 prog_modes | sed 's/.*= *//; s/;//; s/PM_//g' || true)"
[ -n "$MODES" ] || die "avrdude does not know '$MCU', so it cannot be flashed from here."
has() { [[ " ${MODES//|/ } " == *" $1 "* ]]; }

case "$PROBE" in
  atmelice)  PREF="JTAG UPDI PDI TPI debugWIRE ISP" ;;
  avrispmk2) PREF="PDI TPI ISP" ;;
  *) die "probe must be atmelice or avrispmk2" ;;
esac

if [ "$IFACE" = auto ]; then
  for m in $PREF; do has "$m" && { IFACE="$(echo "$m" | tr 'A-Z' 'a-z')"; break; }; done
  [ "$IFACE" != auto ] || die "$MCU has no interface the $PROBE supports (chip: $MODES)"
fi
case "$IFACE" in
  jtag)      has JTAG      || die "$MCU has no megaAVR JTAG ($MODES)" ;;
  updi)      has UPDI      || die "$MCU has no UPDI ($MODES)" ;;
  pdi)       has PDI       || die "$MCU has no PDI ($MODES)" ;;
  tpi)       has TPI       || die "$MCU has no TPI ($MODES)" ;;
  debugwire) has debugWIRE || die "$MCU has no debugWIRE ($MODES)" ;;
  isp)       has ISP       || die "$MCU has no ISP ($MODES)" ;;
  swd) die "SWD is for 32-bit SAM parts; $MCU uses $MODES" ;;
  *) die "interface must be auto, jtag, updi, pdi, tpi, debugwire or isp" ;;
esac

if [ "$PROBE" = atmelice ]; then
  case "$IFACE" in
    jtag) PROGRAMMER=atmelice ;;       updi) PROGRAMMER=atmelice_updi ;;
    pdi)  PROGRAMMER=atmelice_pdi ;;   tpi)  PROGRAMMER=atmelice_tpi ;;
    debugwire|isp) PROGRAMMER=atmelice_isp ;;
  esac
else
  case "$IFACE" in
    isp|pdi|tpi) PROGRAMMER=avrispmkII ;;
    *) die "the Olimex AVR-ISP-MK2 only does ISP, PDI and TPI, not $IFACE" ;;
  esac
fi

# ISP clock must stay below F_CPU/4. avrdude -B is the SCK period in microseconds;
# use 8e6/F_CPU (1 MHz chip -> 8 us = 125 kHz, 16 MHz chip -> 1 us = 1 MHz).
AVRDUDE_FLAGS=""
if [ "$IFACE" = isp ] || [ "$IFACE" = debugwire ]; then
  B=$(( (8000000 + F_CPU - 1) / F_CPU )); [ "$B" -lt 1 ] && B=1
  AVRDUDE_FLAGS="-B $B"
fi

# 4. Debugging support in this container (AVaRICE)
DEBUG=no
if [ "$PROBE" = atmelice ]; then
  case "$IFACE" in jtag|pdi|debugwire) DEBUG=yes ;; esac
fi

# JTAG clock: at most F_CPU/4, capped at 1 MHz
JTAG_KHZ=$(( F_CPU / 4000 )); [ "$JTAG_KHZ" -gt 1000 ] && JTAG_KHZ=1000

cat > "$ROOT/project.mk" <<EOF
# Generated by scripts/configure.sh — run the VS Code task "Configure project" to change.
ARCH       := avr
MCU        := $MCU
F_CPU      := ${F_CPU}UL
COMPILER   := $COMPILER
INTERFACE  := $IFACE
PROBE      := $PROBE
PROGRAMMER := $PROGRAMMER
AVRDUDE_FLAGS := $AVRDUDE_FLAGS
JTAG_CLOCK := ${JTAG_KHZ}khz
EOF

mkdir -p "$ROOT/.vscode"
cat > "$ROOT/.vscode/c_cpp_properties.json" <<EOF
{
  "configurations": [
    {
      "name": "AVR $MCU",
      "compilerPath": "/usr/bin/avr-gcc",
      "compilerArgs": ["-mmcu=$MCU"],
      "compileCommands": "\${workspaceFolder}/compile_commands.json",
      "defines": ["F_CPU=${F_CPU}UL"],
      "includePath": ["\${workspaceFolder}/src/**"],
      "cStandard": "gnu11",
      "intelliSenseMode": "gcc-x86"
    }
  ],
  "version": 4
}
EOF

echo
echo "  MCU        $MCU   (chip interfaces: $MODES)"
echo "  Compiler   $COMPILER"
echo "  Clock      $F_CPU Hz"
echo "  Probe      $PROBE"
echo "  Interface  $IFACE  -> avrdude -c $PROGRAMMER $AVRDUDE_FLAGS"
if [ "$DEBUG" = yes ]; then
  echo "  Debugging  yes (AVaRICE, F5)"
  [ "$IFACE" = debugwire ] && echo "  Note       debugWIRE needs the DWEN fuse set; ISP stops working while it is on."
  [ "$IFACE" = jtag ] && echo "  Note       run task 'Enable on-chip debug (OCDEN fuse)' once per chip."
else
  if [ "$PROBE" = avrispmk2 ]; then
    echo "  Debugging  no: the AVR-ISP-MK2 is a programmer only. Build and flash work."
  else
    echo "  Debugging  no: AVaRICE does not support $IFACE. Build and flash still work."
  fi
fi
echo
echo "Saved to project.mk. The next Build recompiles everything for the new settings."
