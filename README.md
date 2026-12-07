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
- [Testing and simulation](#testing-and-simulation)
- [Automatic checks (CI)](#automatic-checks-ci)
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
4. Check `project.mk` for the target configuration. Use **Terminal > Run Task >
   Configure project** to select the MCU, compiler, clock, probe and interface for
   your hardware. Do not assume a checked-out workspace uses the fallback defaults.
5. `Ctrl+Shift+B` to build, task **Flash (configured probe)** to program, `F5` to debug.

## Everyday use

The status bar shows quick-run buttons for **Build**, **Flash (configured probe)**,
**Lint: all**, and **Debug AVR** when the configured probe and interface support
debugging. The Debug AVR button starts the same session as `F5`. The dev container
installs the workspace debug-status-bar extension during setup; if it is missing,
run `bash scripts/install-debug-statusbar.sh` in the container and reload the
VS Code window. The other quick-run buttons use the recommended **Tasks Statusbar**
extension; run **Dev Containers: Rebuild Container** to install it if needed.
**Configure project** remains available from **Terminal > Run Task**.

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
| Unit tests on the PC (GoogleTest) | Task *Test: unit tests (PC)* | `make test` |
| Firmware tests in the simulator | Task *Test: simulator tests* | `make sim-test` |
| Run firmware in the simulator | Task *Simulator: run firmware* | `make sim` |
| Debug without hardware | **Run and Debug** > *Debug in simulator (simavr)* | `make sim-gdb` + `avr-gdb` |
| Build / view docs | Tasks *Docs: build* / *Docs: serve* | `make docs` / `make docs-serve` |
| Change MCU, clock, compiler, probe | Task *Configure project* | `scripts/configure.sh` |
| Install MPLAB XC8 | Task *Install MPLAB XC8*, or offered by *Configure project* | `bash scripts/install-xc8.sh` |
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
| MCU | common parts, or any name via *Configure project (type MCU name)* | Rejected if avr-gcc/avr-libc or avrdude don't know it |
| Compiler | `gcc` (avr-gcc, default), `xc8` | If `xc8` is picked but not installed, it offers to install it (see below) |
| Clock | 1 to 24 MHz | Sets `F_CPU` and a safe JTAG/ISP clock |
| Interface | `auto`, jtag, updi, pdi, tpi, debugwire, isp | `auto` picks the best interface the chip *and* probe support |
| Probe | Atmel-ICE, Olimex AVR-ISP-MK2 | Picks the matching avrdude programmer |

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

## Testing and simulation

Two kinds of automated tests, both in the container and in CI:

| | Unit tests | Simulator tests |
|---|---|---|
| Runs | your C modules, compiled for the PC | the real `build/firmware.elf` in simavr |
| Written in | C++ with GoogleTest, `tests/unit/test_<module>.cpp` | Python `unittest`, `tests/sim/test_*.py` |
| Checks | logic: state machines, parsers, calculations | timing, pin levels, UART output |
| Command | `make test` | `make sim-test` |

**Keep hardware access in thin driver modules.** Only modules that don't touch
registers compile on the PC. The example shows the split: `src/blink.c` is the timing
logic (tested in `tests/unit/test_blink.cpp`), `src/led.c` the LED register access,
and `main.c` ties them together.

**Add a unit test:** for `src/foo.c`, create `tests/unit/test_foo.cpp`; `make test`
finds it and compiles `src/foo.c` with it. Include C headers inside `extern "C" { }`.
Tests run with AddressSanitizer and UndefinedBehaviorSanitizer, so out-of-bounds
access or signed overflow fails the test. Pass GoogleTest options with
`make test GTEST_ARGS=--gtest_filter=Blink.*`.

**Simulator tests** run the firmware with `tests/sim/simrun` (a small runner built on
simavr's library) and get every pin change and UART line with its simulated time:

```python
import simavr
result = simavr.run(3000, pins=["B7"], uarts=[0])   # 3 s of simulated time
result.edges("B7")      # times in microseconds at which PB7 changed
result.lines("0")       # text lines sent on UART0
```

`make sim` prints the same events for a quick look (`make sim SIM_MS=5000 SIM_PINS="B7 E1"`).
To end a simulation early, the firmware can run `cli(); sleep_cpu();`.

**Debug without hardware:** pick *Debug in simulator (simavr)* in **Run and Debug**.
It starts simavr with a GDB server on port 1234 and stops at `main`, with breakpoints,
stepping and variables as on the real chip.

**ATmega640 in simavr:** simavr has no ATmega640 model. The Makefile uses its
**ATmega1280** model instead (`SIM_MCU`): the same chip family with the same pins,
peripherals, RAM and vector table, only with 128 KB instead of 64 KB flash. `make size`
still checks against the ATmega640. For other MCUs, `SIM_MCU` defaults to the MCU
itself; `simavr --list-cores` shows what simavr supports (no UPDI parts such as the
ATmega4809 or AVR-Dx). The simulator is not cycle-exact for every peripheral, so
confirm timing-critical code on the board.

## Automatic checks (CI)

`.github/workflows/ci.yml` runs on every pull request, on pushes to `main` and on demand
(**Actions > CI > Run workflow**). It builds the image from `.devcontainer/Dockerfile`,
so CI uses the same tool versions as your container, and runs:

1. `make EXTRA_CFLAGS=-Werror` (a compiler warning fails the build)
2. `make -k lint`
3. `make test`
4. `make sim-test`

The firmware (`.elf`, `.hex`, `.map`) and the unit test report are attached to each run
as artifacts. The image layers are cached between runs, so only the first run rebuilds
the image fully. To make the checks required before merging, turn on branch protection
for `main` in the repository settings and require the *Build and check* check.

## Documentation

`make docs` writes HTML with call and include graphs to `build/docs/html`.
The start page is [docs/mainpage.md](docs/mainpage.md). Write Doxygen comments in the
style of [src/main.c](src/main.c): type `/**` above a function and press Enter.

## AI-assisted development (Claude Code)

The dev container feature installs the **Claude Code CLI** and the recommended
VS Code extension. Open the Claude panel in VS Code, or run `claude` in the terminal,
and sign in. The repository's [CLAUDE.md](CLAUDE.md) describes the project coding and
hardware rules. Claude Code requires a Claude subscription or API account; check the
terms of the plan you use.

## Repository layout

```
.devcontainer/             Dockerfile, devcontainer.json
.vscode/                   tasks, F5 debug launch, IntelliSense config
.github/workflows/ci.yml   automatic checks on GitHub (build, lint, tests)
docs/                      setup guides, udev rules, coding standard, licenses, Doxygen main page
include/                   public headers (empty for now)
scripts/configure.sh       MCU / compiler / probe configuration
scripts/barr_check.py      BARR-C:2018 rule checker
src/                       firmware sources (blink example: main.c, blink.c logic, led.c driver)
tests/unit/                GoogleTest unit tests, run on the PC (make test)
tests/sim/                 simavr runner and simulator tests (make sim-test)
.clang-format .clang-tidy  coding standard (layout / checks)
cppcheck-suppressions.txt  justified cppcheck suppressions
Doxyfile                   Doxygen settings
CLAUDE.md                  rules for AI-assisted development
Makefile                   build, flash, debug, lint, tests, simulator, docs
project.mk                 current target settings (written by Configure project)
```

Generated files (`build/`, `compile_commands.json`, and the generated IntelliSense
configuration) are not committed; see `.gitignore`.

## Tools and licenses

All default tools are open source and allow commercial use of the firmware you build.
One obligation reaches your product: include the **avr-libc BSD copyright notice** in
your product documentation. Details per tool: [docs/LICENSES.md](docs/LICENSES.md).

| Job | Tool | Version policy |
|---|---|---|
| Compile | avr-gcc + binutils-avr / avr-libc | Ubuntu 26.04 packages; not pinned |
| Flash, fuses | avrdude | Ubuntu 26.04 package; not pinned |
| Debug | AVaRICE + avr-gdb | Ubuntu 26.04 packages; not pinned |
| Format, checks | clang-format, clang-tidy | Ubuntu 26.04 packages; not pinned |
| BARR-C:2018 checks | scripts/barr_check.py + cppcheck (bugs) | Project script / Ubuntu 26.04 package |
| Documentation | Doxygen + Graphviz | Ubuntu 26.04 packages; not pinned |
| Unit tests | GoogleTest + g++ | Ubuntu 26.04 packages; not pinned |
| Simulator | simavr (library and CLI) | Ubuntu 26.04 packages; not pinned |
| CI | GitHub Actions | `.github/workflows/ci.yml` |
| AI assistant | Claude Code (dev container feature) | latest, auto-updates |
| Optional compiler | MPLAB XC8 | Installed on demand into a volume (default version 3.10) |

The Dockerfile installs packages from Ubuntu 26.04 without version pins, so the exact
tool versions can change when the image is rebuilt. Check the installed version with
the tool's `--version` option when reproducing a build.

## Hardware notes

- `src/led.c` assumes an LED on **PB7** and a 16 MHz crystal (Arduino-Mega style). Adjust
  for your board.
- A new ATmega640 runs at **1 MHz** (internal 8 MHz / 8). Choose clock `1000000` until the
  clock fuses are set, or JTAG/ISP will be too fast.
- Clear **OCDEN** again (hfuse bit 7 = 1) on production parts: it increases power use.
- Probe troubleshooting: [docs/WINDOWS-WSL-USB.md](docs/WINDOWS-WSL-USB.md#troubleshooting).

## License

Copyright (c) 2026 Teer. All rights reserved.

<!-- TODO: replace with your license (e.g. proprietary, MIT, Apache-2.0) before publishing. -->
