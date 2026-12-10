# Project rules for Claude

Firmware for Microchip MCUs, all inside the dev container (see README.md for the tools):

- 8-bit AVR (`ARCH := avr`, default ATmega640): avr-gcc or MPLAB XC8, avrdude, AVaRICE.
- 32-bit SAM Arm Cortex-M (`ARCH := sam`, e.g. ATSAME54P20A): MPLAB XC32 or
  arm-none-eabi-gcc, Device Family Pack + ARM.CMSIS, OpenOCD over SWD, gdb-multiarch.

`project.mk` says which one is active. Shared code goes in `src/`, architecture code in
`src/avr/` or `src/sam/`; only the active one is built and linted.

## Before you say you're done

1. `make` builds without warnings.
2. `make lint` passes: clang-format, clang-tidy, BARR-C checker (`make barr`),
   cppcheck and Doxygen.
   Fix findings in the code. Do not add suppressions, `NOLINT` or
   `cppcheck-suppress` / `barr-ignore` comments unless the user agrees; if they do, write the reason
   next to it and, for project-wide ones, in `cppcheck-suppressions.txt`.
3. Report the `make size` output when flash or RAM use changed.

## Coding standard: BARR-C:2018

Full rule mapping: docs/CODING-STANDARD.md. Where a tool and BARR-C disagree, the
tool wins: follow the "Project adaptations" table there (e.g. `break` indented with
the case body, avr-libc `ISR()` names). The essentials:

- Layout comes from `.clang-format` (it runs automatically after your edits): return
  type on its own line in definitions, one space before `(` only in the definition.
- Modules: lowercase file names, one `.h` per `.c`, `foo.c` includes `foo.h`, header
  guard `FOO_H`, no variable storage or `extern` in headers.
- Public functions and types start with the module name: `led_init()`, `led_state_t`.
  Private functions are `static`. Macros UPPERCASE; types end in `_t`, via `typedef`.
- Variable prefixes, in the order `[g][p|pp][b|h]_`: `g_count`, `p_reg`, `pp_table`,
  `b_is_ready`, `gb_done`, `gp_buffer`, `h_file`. Names 3 to 31 characters, no leading `_`.
- Fixed-width types (`uint8_t`, `int16_t`); never `short`/`long`; avoid plain `int`
  except `int main`. Unsigned constants with a `u`/`U` suffix. Avoid floating point.
- No bitwise operations on signed values; don't mix signed and unsigned.
- Constant on the left of `==`: `if (NULL == p_buf)`.
- Braces on every block; every `switch` has `default`; every `else if` chain ends
  with `else`; no assignments in `if`; infinite loops are `for (;;)`.
- Prefer one `return` at the bottom; avoid `goto` and `continue`; never `auto`,
  `register`, `abort`, `exit`, `setjmp`, `longjmp`.
- Every cast gets a comment saying why it is safe.
- No magic numbers: named macros or `const` values.
- `volatile` for anything shared with an ISR; keep ISRs short.
- Doxygen comment on every file (`@file`, `@brief`), function (`@brief`,
  `@param[in/out]`, `@return`), macro, type and global. Comments never contain
  `/*`, `//` or `\`; no commented-out code (use `#if 0`).
- Files end with `/*** end of file ***/`.

## Hardware: ask first, never guess

- **Never write fuses or lock bits** (`-U hfuse:w`, `lfuse`, `efuse`, `lock`,
  `make ocd-enable`) or their SAM equivalents (OpenOCD `atsame5 userpage`,
  `at91samd nvmuserrow`/`bootloader`/`set-security`, `atsamv gpnvm`). These are
  blocked by a hook; ask the user to run them.
- Ask before `make flash`, `avrdude`, `openocd` and starting the debugger: a board may be
  connected to real hardware.
- Register names, bit positions and timings must come from the datasheet for the MCU
  in `project.mk`, or from avr-libc's `<avr/ioXXX.h>` header, or (SAM) the Device Family
  Pack's headers in `DFP_DIR`. If you are not sure, say so and ask for the datasheet
  section instead of guessing.
- Delays with `_delay_ms()`/`_delay_us()` need a compile-time constant argument and
  the correct `F_CPU`.

## Project layout

- `src/` shared sources, `src/avr/` and `src/sam/` per architecture, `include/` public
  headers, `mk/avr.mk` and `mk/sam.mk` architecture rules, `build/` output (not in git).
- Never run `scripts/install-xc8.sh`, `scripts/install-xc32.sh` or `scripts/install-xc.sh`,
  or set `XC8_ACCEPT_LICENSE`/`XC32_ACCEPT_LICENSE`: installing an XC compiler means
  accepting Microchip's license, which only the user can do.
- `project.mk` holds MCU, clock, compiler and probe; change it only through
  `scripts/configure.sh` and only when asked.
- Don't edit `.devcontainer/`, `.clang-format`, `.clang-tidy` or the Doxyfile unless the
  user asks.
