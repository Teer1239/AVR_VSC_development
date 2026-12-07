# AVR firmware: dev container for VS Code

Build, flash, debug, lint and document AVR firmware from VS Code. Every tool runs
in a Docker dev container, so a new machine is ready after one "Reopen in Container".

Set up for an **ATmega640** with an **Atmel-ICE** (JTAG, flash + debug) or an
**Olimex AVR-ISP-MK2** (ISP/PDI/TPI, flash only). Other AVR chips are one menu
choice away. Works on **Windows (WSL2)** and **Linux**.

## Contents

- [Requirements](#requirements)
- [Getting started](#getting-started)
- [Everyday use](#everyday-use)
- [Choosing MCU, compiler and probe](#choosing-mcu-compiler-and-probe)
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
| USB to container | [usbipd-win](docs/WINDOWS-WSL-USB.md) | nothing extra |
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
4. **Terminal > Run Task > Configure project** if you use something other than
   ATmega640 / 16 MHz / Atmel-ICE.
5. `Ctrl+Shift+B` to build, task **Flash (configured probe)** to program, `F5` to debug.

## Everyday use

The status bar shows quick-run buttons for **Build**, **Flash (configured probe)**,
**Lint: all**, and **Debug AVR** when the configured probe and interface support
debugging. The Debug AVR button starts the same session as `F5`. The first time,
run `bash scripts/install-debug-statusbar.sh` in the container and reload the
VS Code window to install the workspace extension. The other quick-run buttons
use the recommended **Tasks Statusbar** extension; run **Dev Containers: Rebuild
Container** to install it if needed. **Configure project** remains available from
**Terminal > Run Task**.

| Want to | VS Code | Terminal |
|---|---|---|
| Build | `Ctrl+Shift+B` | `make` |
| Flash | Status-bar button *Flash (configured probe)* | `make flash` |
| Debug (flash + break at `main`) | Status-bar button *Debug AVR*, **Run and Debug**, or `F5` | `make gdbserver` + `avr-gdb` |
| Read fuses | Task *Read fuses* | `make fuses-read` |
| Enable on-chip debug (once per chip, JTAG) | Task *Enable on-chip debug (OCDEN fuse)* | `make ocd-enable` |
| Format code | Automatic on save | `make format` |
| Check everything before commit | Task *Lint: all* | `make lint` |
| BARR-C rule check only | Task *Lint: BARR-C rules* | `make barr` |
| Build / view docs | Tasks *Docs: build* / *Docs: serve* | `make docs` / `make docs-serve` |
| Change MCU, clock, compiler, probe | Task *Configure project* | `scripts/configure.sh` |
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

**Configure project** asks five questions and saves the answers in `project.mk`
(committed, so everyone builds the same target):

| Question | Options | What happens |
|---|---|---|
| MCU | common parts, or any name via *Configure project (type MCU name)* | Rejected if avr-gcc/avr-libc or avrdude don't know it |
| Compiler | `gcc` (avr-gcc, default), `xc8` | `xc8` only if enabled in the container (see below) |
| Clock | 1 to 24 MHz | Sets `F_CPU` and a safe JTAG/ISP clock |
| Interface | `auto`, jtag, updi, pdi, tpi, debugwire, isp | `auto` picks the best interface the chip *and* probe support |
| Probe | Atmel-ICE, Olimex AVR-ISP-MK2 | Picks the matching avrdude programmer |

Debugging works with the Atmel-ICE on JTAG, PDI and debugWIRE chips. UPDI chips
(ATmega4809, AVR-Dx, tinyAVR 0/1/2) and the AVR-ISP-MK2 can build and flash only.

**Microchip XC8** (proprietary, free mode) is not installed in the default container.
The project can use it if `xc8-cc` is installed separately. Never push an image containing
XC8 to a public registry; XC8 may not be redistributed.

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
style of [src/main.c](src/main.c): type `/**` above a function and press Enter.

## AI-assisted development (Claude Code)

The container installs **Claude Code** (CLI and VS Code extension). Open the Claude panel
in VS Code, or run `claude` in the terminal, and sign in once. The sign-in is kept in a
Docker volume, so it survives container rebuilds.

The repository gives Claude the project's rules:

| File | What it does |
|---|---|
| [`CLAUDE.md`](CLAUDE.md) | Coding standard, "run `make lint` before done", hardware rules |
| [`.claude/settings.json`](.claude/settings.json) | Build/lint/docs run without prompts; flashing, debugger, `avrdude` and configuration changes ask first; fuse and lock-bit writes are denied |
| `.claude/hooks/guard-hardware.sh` | Blocks any command that writes fuses or lock bits, also inside chained commands |
| `.claude/hooks/format.sh` | Runs clang-format on every C/C++ file Claude edits |

Personal overrides go in `.claude/settings.local.json` and `CLAUDE.local.md`; both are
git-ignored. Claude Code needs a Claude subscription or API account; for commercial work
use a plan whose terms exclude training on your code (Team, Enterprise or API).

## Repository layout

```
.claude/                   Claude Code permissions and hooks (shared)
.devcontainer/             Dockerfile, devcontainer.json
.vscode/                   tasks, F5 debug launch, IntelliSense config
docs/                      setup guides, udev rules, coding standard, licenses, Doxygen main page
include/                   public headers (empty for now)
scripts/configure.sh       MCU / compiler / probe configuration
scripts/barr_check.py      BARR-C:2018 rule checker
src/                       firmware sources (main.c: blink example)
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
One obligation reaches your product: include the **avr-libc BSD copyright notice** in
your product documentation. Details per tool: [docs/LICENSES.md](docs/LICENSES.md).

| Job | Tool | Version (tested 2026-12-07) |
|---|---|---|
| Compile | avr-gcc + binutils-avr / avr-libc | 14.3 / 2.43 / 2.2.1 |
| Flash, fuses | avrdude | 7.1 |
| Debug | AVaRICE + avr-gdb | 2.14 / 17.1 |
| Format, checks | clang-format, clang-tidy | 21 |
| BARR-C:2018 checks | scripts/barr_check.py + cppcheck (bugs) | — / 2.19 |
| Documentation | Doxygen + Graphviz | 1.15 / 14.1 |
| AI assistant | Claude Code (dev container feature) | latest, auto-updates |
| Optional compiler | MPLAB XC8 | 3.10 (not tested) |

## Hardware notes

- `src/main.c` assumes an LED on **PB7** and a 16 MHz crystal (Arduino-Mega style). Adjust
  for your board.
- A new ATmega640 runs at **1 MHz** (internal 8 MHz / 8). Choose clock `1000000` until the
  clock fuses are set, or JTAG/ISP will be too fast.
- Clear **OCDEN** again (hfuse bit 7 = 1) on production parts: it increases power use.
- Probe troubleshooting: [docs/WINDOWS-WSL-USB.md](docs/WINDOWS-WSL-USB.md#troubleshooting).

## License

Copyright (c) 2026 Teer. All rights reserved.

<!-- TODO: replace with your license (e.g. proprietary, MIT, Apache-2.0) before publishing. -->
