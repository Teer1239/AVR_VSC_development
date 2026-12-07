# Licenses of the tools in this container

Short version: with the default image (no XC8), you can sell products built with it.
The only obligation that reaches your firmware is the **avr-libc copyright notice**
(see below). The tools themselves are GPL, which only matters if you redistribute the
tools, not the firmware they produce.

*Not legal advice. Summary written 2026-12-07 from the projects' license files.*

## What ends up inside your firmware

| Component | License | What it means for your product |
|---|---|---|
| **libgcc** (helper routines avr-gcc links in) | GPL-3.0 + **GCC Runtime Library Exception** | No obligations. The exception exists so firmware compiled with GCC can be closed source. |
| **avr-libc** (`<avr/io.h>`, `_delay_ms`, startup code, printf, …) | Modified **BSD** (3-clause) | You may keep your source closed. When you distribute binaries (a device with firmware is a binary distribution), **reproduce the avr-libc copyright notice and license text in your product documentation** or other materials (manual, About page, a "third-party licenses" leaflet/PDF). It is in the container at `/usr/share/doc/avr-libc/copyright`. |
| **Your own code** | Yours | Any license you choose. |
| **XC8 runtime libraries** (only if you build with XC8) | Microchip license | Microchip permits use of compiled output in products; check the EULA shipped with the installer. Note that XC8 for AVR is itself GCC-based. |

## Tools that do not end up in the firmware

| Tool | License | Notes |
|---|---|---|
| avr-gcc, binutils-avr | GPL-3.0 | Using it, even commercially, creates no obligations for your code. |
| avrdude | GPL-2.0 | Programming tool only. |
| AVaRICE | GPL-2.0 | GDB server only. |
| avr-gdb | GPL-3.0 | Debugger only. |
| Ubuntu 26.04 base image | Mixed free licenses | Fine for internal use and for sharing the image. |
| MPLAB XC8 (optional) | **Proprietary** Microchip EULA | Free to use without a license (lower optimization). **Do not redistribute** it. It is installed on demand by `scripts/install-xc8.sh` into the local Docker volume `microchip-xc8`, never into the image, so the image stays shareable. Don't copy that volume to other people. |
| clang-format, clang-tidy | Apache-2.0 with LLVM exception | Formatting and checking tools only. |
| Doxygen | GPL-2.0 | The generated documentation is yours; Doxygen's GPL does not apply to it. |
| Graphviz | EPL-1.0 | Graph drawing tool only. |
| Doxygen Documentation Generator extension (`cschlosser.doxdocgen`) | MIT | Editor helper only. |
| cppcheck | GPL-3.0 | Checking tool only; no effect on your code. |
| GoogleTest (`libgtest-dev`) | BSD-3-Clause | Linked only into the unit test program on the PC, never into the firmware. If you ever ship test binaries, include its notice. |
| simavr (`simavr`, `libsimavr-dev`) | GPL-3.0-or-later | Simulator only; the firmware runs *in* it and is not affected. `tests/sim/simrun.c` links libsimavr, so that one test tool file is GPL-3.0-or-later (marked in its header). Keep it in the repository as source; it is never part of a product. |
| GitHub Actions used by CI (`actions/checkout`, `actions/upload-artifact`, `docker/setup-buildx-action`, `docker/build-push-action`) | MIT / Apache-2.0 | Run on GitHub's servers; nothing ends up in your firmware. |
| `scripts/barr_check.py` | Part of this project | Written for this project; BARR-C:2018 itself is © Barr Group and free to download, so the rule texts are not copied, only rule numbers. |
| Claude Code (CLI + VS Code extension) | Proprietary, Anthropic's terms | Installed by the dev container feature when the container is built; don't publish an image that contains it. Code it writes for you is yours to use under Anthropic's Commercial Terms (Team/Enterprise/API); check the terms of the plan you use. Commercial plans don't train on your code. |
| VS Code C/C++ extension (`ms-vscode.cpptools`) | Microsoft license | Free to use with VS Code for commercial work; it may only be used with Microsoft's VS Code products. |

## Sharing the container image

- **Default image (open-source only):** you may share or publish it. GPL tools in it
  are distributed unchanged from Ubuntu, whose source packages satisfy the
  "source available" requirement; pointing to the Ubuntu sources is enough for most
  cases. Sharing just the Dockerfile avoids the question entirely.
- **XC8:** lives only in your local `microchip-xc8` volume; each user installs it and accepts Microchip's license themselves.

## Recommendation

Use **avr-gcc + avr-libc** as the default compiler: it is open, current (GCC 14),
needs no license, and avr-libc's single condition is easy to meet. Add XC8 only if
you need MPLAB X project compatibility or Microchip support.
