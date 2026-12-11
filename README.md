# Microchip AVR + SAM firmware: dev container for VS Code

Build, flash, debug, lint and document firmware for Microchip MCUs from VS Code. Every
tool runs in a Docker dev container, so a new machine is ready after one "Reopen in
Container".

- **8-bit AVR**: set up for an **ATmega640** with an **Atmel-ICE** (JTAG, flash + debug)
  or an **Olimex AVR-ISP-MK2** (ISP/PDI/TPI, flash only). Compiler avr-gcc or MPLAB XC8.
- **32-bit SAM (Arm Cortex-M)**: e.g. **ATSAME54P20A** with the **Atmel-ICE** over SWD
  (flash + debug). Compiler **MPLAB XC32** or arm-none-eabi-gcc. See
  [32-bit SAM with MPLAB XC32](#32-bit-sam-with-mplab-xc32).

Other chips are one menu choice away. Works on **Windows (WSL2)** and **Linux**.

## Contents

- [Requirements](#requirements)
- [Getting started](#getting-started)
- [Everyday use](#everyday-use)
- [Choosing MCU, compiler and probe](#choosing-mcu-compiler-and-probe)
- [32-bit SAM with MPLAB XC32](#32-bit-sam-with-mplab-xc32)
- [Coding standard](#coding-standard)
- [Documentation](#documentation)
- [AI-assisted development (Claude Code)](#ai-assisted-development-claude-code)
- [Repository layout](#repository-layout)
- [Tools and licenses](#tools-and-licenses)
- [Hardware notes](#hardware-notes)
- [License](#license)

## Requirements

| | Windows | Linux |
|---|---|---|
| Docker | Docker Engine inside WSL2 Ubuntu (recommended) | Docker Engine (not rootless) |
| Editor | VS Code + **WSL** + **Dev Containers** extensions | VS Code + **Dev Containers** extension |
| USB to container | [usbipd-win](docs/WINDOWS-WSL-USB.md) (command line, or the optional [WSL USB Manager GUI](docs/WINDOWS-WSL-USB.md#optional-wsl-usb-manager-gui)) | nothing extra |
| Probe permissions | [`docs/99-avr-probes.rules`](docs/99-avr-probes.rules) in WSL | same file on the host |

macOS is not supported for flashing/debugging (Docker on macOS has no USB access).

## Getting started

1. **One-time host setup.** Windows: follow [docs/WINDOWS-WSL-USB.md](docs/WINDOWS-WSL-USB.md).
   Linux: install the udev rule:
   ```bash
   sudo cp docs/99-avr-probes.rules /etc/udev/rules.d/
   sudo udevadm control --reload-rules && sudo udevadm trigger
   ```
2. **Clone** (on Windows: inside WSL, e.g. `~/projects`, not under `/mnt/c`):
   ```bash
   git clone <your-repo-url> avr-project && cd avr-project && code .
   ```
3. In VS Code: **Dev Containers: Reopen in Container**. The first build takes a few minutes.
4. Check `project.mk` for the target configuration. Use **Terminal > Run Task >
   Configure project** to select the MCU, compiler, clock, probe and interface for
   your hardware. Do not assume a checked-out workspace uses the fallback defaults.
5. `Ctrl+Shift+B` to build, task **Flash (configured probe)** to program, `F5` to debug.

## Everyday use

The status bar shows quick-run buttons for **Build**, **Flash (configured probe)**,
**Lint: all**, and **Debug AVR** or **Debug SAM** when the configured probe and
interface support debugging. The Debug button starts the same session as `F5` (pick
*Debug AVR (Atmel-ICE)* or *Debug SAM (Atmel-ICE)* in **Run and Debug** to match
`project.mk`). The dev container
installs the workspace debug-status-bar extension during setup; if it is missing,
run `bash scripts/install-debug-statusbar.sh` in the container and reload the
VS Code window. The other quick-run buttons use the recommended **Tasks Statusbar**
extension; run **Dev Containers: Rebuild Container** to install it if needed.
**Configure project** remains available from **Terminal > Run Task**.

| Want to | VS Code | Terminal |
|---|---|---|
| Build | `Ctrl+Shift+B` | `make` |
| Flash | Status-bar button *Flash (configured probe)* | `make flash` |
| Debug (flash + break at `main`) | Status-bar button *Debug AVR* / *Debug SAM*, **Run and Debug**, or `F5` | `make gdbserver` + `avr-gdb` / `gdb-multiarch` |
| Read fuses (AVR) | Task *Read fuses (AVR)* | `make fuses-read` |
| Enable on-chip debug (AVR, once per chip, JTAG) | Task *Enable on-chip debug (AVR OCDEN fuse)* | `make ocd-enable` |
| Format code | Automatic on save | `make format` |
| Check everything before commit | Task *Lint: all* | `make lint` |
| BARR-C rule check only | Task *Lint: BARR-C rules* | `make barr` |
| Build / view docs | Tasks *Docs: build* / *Docs: serve* | `make docs` / `make docs-serve` |
| Change MCU, clock, compiler, probe | Task *Configure project* | `scripts/configure.sh` |
| Install MPLAB XC8 | Task *Install MPLAB XC8*, or offered by *Configure project* | `bash scripts/install-xc8.sh` |
| Install MPLAB XC32 | Task *Install MPLAB XC32*, or offered by *Configure project* | `bash scripts/install-xc32.sh` |
| Clean | Task *Clean* | `make clean` |

Run *Docs: serve* to build the documentation and start its local server; VS Code forwards
port 8000 and offers to open it in your browser.

### Keyboard shortcuts

`Ctrl+Shift+B` already builds the project. To add shortcuts for the other quick
actions, open **Preferences: Open Keyboard Shortcuts (JSON)** in VS Code and add
these entries inside the top-level array:

```json
[
  {
    "key": "ctrl+alt+p",
    "command": "workbench.action.tasks.runTask",
    "args": "Configure project"
  },
  {
    "key": "ctrl+alt+m",
    "command": "workbench.action.tasks.runTask",
    "args": "Configure project (type MCU name)"
  },
  {
    "key": "ctrl+alt+l",
    "command": "workbench.action.tasks.runTask",
    "args": "Lint: all"
  }
]
```

VS Code stores keyboard shortcuts in your personal settings, not in the project,
so add these once on each machine. Change a key if it conflicts with an existing
shortcut.

## Choosing MCU, compiler and probe

**Configure project** asks five questions and saves the answers in `project.mk`,
the workspace's target configuration:

| Question | Options | What happens |
|---|---|---|
| MCU | common parts, or any name via *Configure project (type MCU name)* | Names starting with `atsam` are 32-bit SAM, the rest AVR. AVR: rejected if avr-gcc/avr-libc or avrdude don't know it. SAM: see [below](#32-bit-sam-with-mplab-xc32) |
| Compiler | `gcc` (avr-gcc or arm-none-eabi-gcc, default), `xc8` (AVR), `xc32` (SAM) | If `xc8`/`xc32` is picked but not installed, it offers to install it (see below) |
| Clock | AVR 1 to 24 MHz; SAM the core clock | Sets `F_CPU` (AVR: and a safe JTAG/ISP clock) |
| Interface | `auto`, jtag, updi, pdi, tpi, debugwire, isp, swd | `auto` picks the best interface the chip *and* probe support (SAM: always SWD) |
| Probe | Atmel-ICE, Olimex AVR-ISP-MK2 | Picks the matching avrdude programmer (SAM: Atmel-ICE only) |

Debugging works with the Atmel-ICE on JTAG, PDI and debugWIRE chips. UPDI chips
(ATmega4809, AVR-Dx, tinyAVR 0/1/2) and the AVR-ISP-MK2 can build and flash only.

**Microchip MPLAB XC8** (proprietary, Free mode) is installed on demand. Pick `xc8` in
*Configure project*: if it is missing, the task asks to download and install it, and you
accept Microchip's license by typing `yes`. You can also run the task **Install MPLAB XC8**
(or `bash scripts/install-xc8.sh 3.10`). It goes into the Docker volume `microchip-xc8`
mounted at `/opt/microchip`, so it survives container rebuilds, is shared by your
projects on this machine, and is never part of the image (XC8 may not be redistributed).
If the download link changes, download the Linux installer from microchip.com/xc8 and run
`XC8_URL=file:///path/to/installer.run bash scripts/install-xc8.sh <version>`.
To remove it: `docker volume rm microchip-xc8` on the host.

## 32-bit SAM with MPLAB XC32

Pick a SAM device (for example `atsame54p20a`) and `xc32` in **Configure project**.
It then:

1. Installs the device support if it is missing, into the `microchip-xc8` volume at
   `/opt/microchip/packs` (the same packs MPLAB X uses): the **Device Family Pack**
   (`Microchip.SAME54_DFP`: device headers, linker scripts, startup code) and
   **ARM.CMSIS** (Cortex-M core headers). `scripts/install-pack.sh` downloads them from
   Microchip's pack server, or from Microchip's GitHub mirror
   ([dev_packs](https://github.com/Microchip-MPLAB-Harmony/dev_packs)) if that fails.
2. Offers to install **MPLAB XC32** if it is missing (task **Install MPLAB XC32**, or
   `bash scripts/install-xc32.sh 6.00`). You accept Microchip's license by typing `yes`.
   It goes into the same volume, at `/opt/microchip/xc32`. Since July 2026 Microchip
   gives all XC compiler optimizations for free; see [docs/LICENSES.md](docs/LICENSES.md).
   If the download link changes, download the Linux installer from microchip.com/xc32 and
   run `XC32_URL=file:///path/to/installer.run bash scripts/install-xc32.sh <version>`.
3. Writes `ARCH := sam`, the core, the pack paths and the OpenOCD target to `project.mk`.

Then build, flash and debug as usual: `Ctrl+Shift+B`, **Flash (configured probe)**,
`F5` or **Debug SAM**. XC32 builds with `-mprocessor=ATSAME54P20A -mdfp=<pack>`,
exactly like MPLAB X, so the pack's linker script and startup code are used.

| | SAM |
|---|---|
| Families | SAM D09/D10/D11, D20/D21, DA1, R21, C20/C21, L21/L22 (Cortex-M0+), **D51/E51/E53/E54** (Cortex-M4F), E70/S70/V70/V71 (Cortex-M7) |
| Compilers | `xc32` (MPLAB XC32, needs install) or `gcc` (arm-none-eabi-gcc + newlib-nano, in the image) |
| Flash, debug | OpenOCD with the Atmel-ICE as CMSIS-DAP probe over **SWD**, `gdb-multiarch` in VS Code |
| Lint, IntelliSense | clang-tidy, cppcheck and IntelliSense read the code with arm-none-eabi-gcc flags and the pack headers, also when you build with XC32 |
| Example | `src/sam/main.c` blinks LED0 on PC18 (SAM E54 Xplained Pro) with SysTick. It uses the `PORT` peripheral of SAM D/E/C/L/R; SAM E70/S70/V7x have `PIO` instead, so adapt the two LED lines there |

Notes:

- **Wiring:** use the Atmel-ICE's **SAM** port (10-pin Cortex debug connector: SWDIO,
  SWCLK, RESET, VTref, GND), not the AVR port.
- **Sources:** shared code goes in `src/`, SAM-only code in `src/sam/`, AVR-only code in
  `src/avr/`. Only the configured architecture is built and linted, so you can delete
  the other folder in a product repository.
- **Clock:** the SAM E54 starts at 48 MHz, the SAM D21 at 1 MHz. Enter the clock your
  code runs at; configure warns if it differs from the reset clock.
- **FPU:** XC32's startup code switches on the Cortex-M4F/M7 FPU. The pack's GCC startup
  code does not, so `gcc` builds use software floating point. BARR-C asks you to avoid
  floating point anyway.
- **Fuses:** the SAM "fuses" are the NVM user page (`atsame5 userpage`, BOOTPROT,
  security bit). The Makefile never writes them, and Claude Code is blocked from it.
- **printf:** `gcc` builds link newlib-nano without system calls. To use `printf`, write
  `_write()` for your UART, or add `--specs=nosys.specs` in `mk/sam.mk`.
- **PIC32MX/MZ (MIPS):** XC32 compiles for them too, but the Atmel-ICE cannot program
  them (they need a PICkit, Snap or ICD), so they are not in the picker.

## Coding standard

The code follows the Barr Group **Embedded C Coding Standard, BARR-C:2018**.

- **clang-format** (`.clang-format`) formats on save: Allman braces, 4 spaces, 80 columns,
  return type on its own line in definitions.
- **clang-tidy** (`.clang-tidy`) shows naming and safety findings in the editor.
- **`scripts/barr_check.py`** (`make barr`) checks the BARR-C rules the other tools can't:
  module prefixes, `b_` Booleans, fixed-width types, `/*** end of file ***/`, constant on
  the left of `==`, header guards and more, reported with the BARR-C rule number.
- **cppcheck** finds bugs and undefined behaviour.
- **Doxygen** fails `make lint` when anything is undocumented (rule 2.2.h).

Run `make lint` before every commit. Every BARR-C rule, the tool that checks it, and what still
needs a human review: [docs/CODING-STANDARD.md](docs/CODING-STANDARD.md).

## Documentation

`make docs` writes HTML with call and include graphs to `build/docs/html`.
The start page is [docs/mainpage.md](docs/mainpage.md). Write Doxygen comments in the
style of [src/avr/main.c](src/avr/main.c): type `/**` above a function and press Enter.

## AI-assisted development (Claude Code)

The dev container feature installs the **Claude Code CLI** and the recommended
VS Code extension. Open the Claude panel in VS Code, or run `claude` in the terminal,
and sign in. The repository's [CLAUDE.md](CLAUDE.md) describes the project coding and
hardware rules. Claude Code requires a Claude subscription or API account; check the
terms of the plan you use.

## Repository layout

```
.devcontainer/             Dockerfile, devcontainer.json
.vscode/                   tasks, F5 debug launches (AVR, SAM), IntelliSense config
docs/                      setup guides, udev rules, coding standard, licenses, Doxygen main page
include/                   public headers (empty for now)
mk/avr.mk mk/sam.mk        architecture rules: compiler flags, flash, debug, lint settings
scripts/configure.sh       MCU / compiler / probe configuration (SAM: configure-sam.sh)
scripts/install-xc*.sh     MPLAB XC8 / XC32 installers (into the /opt/microchip volume)
scripts/install-pack.sh    Device Family Pack / ARM.CMSIS installer
scripts/barr_check.py      BARR-C:2018 rule checker
src/                       shared firmware sources
src/avr/ src/sam/          per-architecture sources (main.c: blink examples)
.clang-format .clang-tidy  coding standard (layout / checks)
cppcheck-suppressions.txt  justified cppcheck suppressions
Doxyfile                   Doxygen settings
CLAUDE.md                  rules for AI-assisted development
Makefile                   build, flash, debug, lint, docs
project.mk                 current target settings (written by Configure project)
```

Generated files (`build/`, `compile_commands.json`, and the generated IntelliSense
configuration) are not committed; see `.gitignore`.

## Tools and licenses

All default tools are open source and allow commercial use of the firmware you build.
What reaches your product are copyright notices for your product documentation:
**avr-libc** (BSD) for AVR; **CMSIS** and the pack's startup code (Apache-2.0), plus
**newlib** for gcc builds, for SAM. Details per tool: [docs/LICENSES.md](docs/LICENSES.md).

| Job | Tool | Version policy |
|---|---|---|
| Compile | avr-gcc + binutils-avr / avr-libc | Ubuntu 26.04 packages; not pinned |
| Flash, fuses | avrdude | Ubuntu 26.04 package; not pinned |
| Debug | AVaRICE + avr-gdb | Ubuntu 26.04 packages; not pinned |
| SAM compile | arm-none-eabi-gcc + newlib-nano | Ubuntu 26.04 packages; not pinned |
| SAM flash, debug | OpenOCD + gdb-multiarch | Ubuntu 26.04 packages; not pinned |
| SAM device support | Device Family Pack + ARM.CMSIS 5.8.0 | Installed on demand into a volume; versions pinned per family in `scripts/configure-sam.sh` |
| Format, checks | clang-format, clang-tidy | Ubuntu 26.04 packages; not pinned |
| BARR-C:2018 checks | scripts/barr_check.py + cppcheck (bugs) | Project script / Ubuntu 26.04 package |
| Documentation | Doxygen + Graphviz | Ubuntu 26.04 packages; not pinned |
| AI assistant | Claude Code (dev container feature) | latest, auto-updates |
| Optional compiler | MPLAB XC8 | Installed on demand into a volume (default version 3.10) |
| Optional compiler | MPLAB XC32 | Installed on demand into a volume (default version 6.00) |

The Dockerfile installs packages from Ubuntu 26.04 without version pins, so the exact
tool versions can change when the image is rebuilt. Check the installed version with
the tool's `--version` option when reproducing a build.

## Hardware notes

- `src/avr/main.c` assumes an LED on **PB7** and a 16 MHz crystal (Arduino-Mega style). Adjust
  for your board.
- A new ATmega640 runs at **1 MHz** (internal 8 MHz / 8). Choose clock `1000000` until the
  clock fuses are set, or JTAG/ISP will be too fast.
- Clear **OCDEN** again (hfuse bit 7 = 1) on production parts: it increases power use.
- Probe troubleshooting: [docs/WINDOWS-WSL-USB.md](docs/WINDOWS-WSL-USB.md#troubleshooting).

## License

Copyright (c) 2026 Teer. All rights reserved.

<!-- TODO: replace with your license (e.g. proprietary, MIT, Apache-2.0) before publishing. -->
