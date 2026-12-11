# Licenses of the tools in this container

Short version: you can sell products built with this container, for AVR and for SAM,
with the open-source compilers or with MPLAB XC8/XC32. What reaches your firmware are
a few **copyright notices** to put in your product documentation (see below). The
tools themselves are GPL or proprietary, which only matters if you redistribute the
tools, not the firmware they produce.

*Not legal advice. Summary written 2026-12-07 (AVR) and 2026-12-10 (SAM, XC32) from
the projects' license files and Microchip's web pages.*

## What ends up inside your firmware: AVR

| Component | License | What it means for your product |
|---|---|---|
| **libgcc** (helper routines avr-gcc links in) | GPL-3.0 + **GCC Runtime Library Exception** | No obligations. The exception exists so firmware compiled with GCC can be closed source. |
| **avr-libc** (`<avr/io.h>`, `_delay_ms`, startup code, printf, …) | Modified **BSD** (3-clause) | You may keep your source closed. When you distribute binaries (a device with firmware is a binary distribution), **reproduce the avr-libc copyright notice and license text in your product documentation** or other materials (manual, About page, a "third-party licenses" leaflet/PDF). It is in the container at `/usr/share/doc/avr-libc/copyright`. |
| **Your own code** | Yours | Any license you choose. |
| **XC8 runtime libraries** (only if you build with XC8) | Microchip license | Microchip permits use of compiled output in products; check the EULA shipped with the installer. Note that XC8 for AVR is itself GCC-based. |

## What ends up inside your firmware: SAM (Arm Cortex-M)

| Component | License | What it means for your product |
|---|---|---|
| **CMSIS core headers** (`core_cm4.h`, SysTick, NVIC helpers; ARM.CMSIS pack) | **Apache-2.0** | Inline functions from these headers are compiled into your firmware. Put the Apache-2.0 license text and Arm's copyright notice in your product's third-party notices. |
| **Startup and system files** from the Device Family Pack (`startup_<device>.c`, `system_<device>.c`; linked automatically by XC32, or by the Makefile with gcc) | **Apache-2.0** (Microchip) | Same as CMSIS: include the Apache-2.0 text and Microchip's copyright notice. |
| **Device headers** from the Device Family Pack (`same54p20a.h`, `component/*.h`) | Microchip license: use "exclusively with Microchip products" | Fine for firmware that runs on Microchip MCUs, which is what they are for. Don't reuse them for other vendors' chips. |
| **XC32 runtime libraries** (only if you build with XC32) | Microchip license | Microchip permits use of compiled output in products; check the EULA shipped with the installer. XC32 is GCC-based, so libgcc comes with the GCC Runtime Library Exception. |
| **newlib-nano + libgcc** (only if you build with arm-none-eabi-gcc) | newlib: collection of BSD-style licenses; libgcc: GPL-3.0 + GCC Runtime Library Exception | You may keep your source closed. Include the newlib notices (`/usr/share/doc/libnewlib-arm-none-eabi/copyright` in the container) in your product's third-party notices. |
| **Your own code** | Yours | Any license you choose. |

## Tools that do not end up in the firmware

| Tool | License | Notes |
|---|---|---|
| avr-gcc, binutils-avr | GPL-3.0 | Using it, even commercially, creates no obligations for your code. |
| avrdude | GPL-2.0 | Programming tool only. |
| AVaRICE | GPL-2.0 | GDB server only. |
| avr-gdb | GPL-3.0 | Debugger only. |
| Ubuntu 26.04 base image | Mixed free licenses | Fine for internal use and for sharing the image. |
| MPLAB XC8 (optional) | **Proprietary** Microchip EULA | Free to use without a license key. **Do not redistribute** it. It is installed on demand by `scripts/install-xc8.sh` into the local Docker volume `microchip-xc8`, never into the image, so the image stays shareable. Don't copy that volume to other people. |
| MPLAB XC32 (optional) | **Proprietary** Microchip EULA | Microchip announced that as of 8 July 2026 all MPLAB XC compiler licenses are free of charge, including all advanced optimizations; XC32 v6.00 and later need no license key for them. **Do not redistribute** it. Installed on demand by `scripts/install-xc32.sh` into the same `microchip-xc8` volume (at `/opt/microchip/xc32`), never into the image. Read the EULA the installer shows before you type `yes`. |
| Device Family Packs, ARM.CMSIS (`/opt/microchip/packs`) | Microchip license / Apache-2.0 | Downloaded on demand by `scripts/install-pack.sh` into the volume, the same files MPLAB X downloads. See the firmware table above. |
| arm-none-eabi-gcc, binutils-arm-none-eabi | GPL-3.0 | Using it, even commercially, creates no obligations for your code. |
| OpenOCD | GPL-2.0 | Flash and GDB server for SAM only. |
| gdb-multiarch | GPL-3.0 | Debugger only. |
| clang-format, clang-tidy | Apache-2.0 with LLVM exception | Formatting and checking tools only. |
| Doxygen | GPL-2.0 | The generated documentation is yours; Doxygen's GPL does not apply to it. |
| Graphviz | EPL-1.0 | Graph drawing tool only. |
| Doxygen Documentation Generator extension (`cschlosser.doxdocgen`) | MIT | Editor helper only. |
| cppcheck | GPL-3.0 | Checking tool only; no effect on your code. |
| `scripts/barr_check.py` | Part of this project | Written for this project; BARR-C:2018 itself is © Barr Group and free to download, so the rule texts are not copied, only rule numbers. |
| Claude Code (CLI + VS Code extension) | Proprietary, Anthropic's terms | Installed by the dev container feature when the container is built; don't publish an image that contains it. Code it writes for you is yours to use under Anthropic's Commercial Terms (Team/Enterprise/API); check the terms of the plan you use. Commercial plans don't train on your code. |
| usbipd-win (Windows host only) | GPL-3.0 | Forwards the probe from Windows to WSL2. Runs on your PC, nothing of it reaches the container or firmware. |
| WSL USB Manager / wsl-usb-gui (Windows host, optional) | GPL-2.0 | GUI for usbipd-win, see [WINDOWS-WSL-USB.md](WINDOWS-WSL-USB.md#optional-wsl-usb-manager-gui). Host-side tool only; no obligations for your products. |
| VS Code C/C++ extension (`ms-vscode.cpptools`) | Microsoft license | Free to use with VS Code for commercial work; it may only be used with Microsoft's VS Code products. |

## Sharing the container image

- **Default image (open-source only):** you may share or publish it. GPL tools in it
  are distributed unchanged from Ubuntu, whose source packages satisfy the
  "source available" requirement; pointing to the Ubuntu sources is enough for most
  cases. Sharing just the Dockerfile avoids the question entirely.
- **XC8, XC32 and device packs:** live only in your local `microchip-xc8` volume; each user installs them and accepts Microchip's license themselves.

## Recommendation

Use **avr-gcc + avr-libc** as the default compiler: it is open, current (GCC 14),
needs no license, and avr-libc's single condition is easy to meet. Add XC8 only if
you need MPLAB X project compatibility or Microchip support.

For **SAM**, both choices are safe for commercial products. **XC32** is Microchip's
supported compiler, matches MPLAB X and Harmony projects, switches the FPU on in its
startup code, and is now free with all optimizations. **arm-none-eabi-gcc** is open
source and needs no license acceptance; it is also what clang-tidy and IntelliSense
use to read your code. Whichever you ship with, keep a third-party notices file with
the Apache-2.0 text (CMSIS, startup files) and, for gcc builds, the newlib notices.

Sources: [MPLAB XC compiler licenses](https://www.microchip.com/en-us/tools-resources/develop/mplab-xc-compilers/licenses),
[MPLAB XC32](https://www.microchip.com/en-us/tools-resources/develop/mplab-xc-compilers/xc32).
