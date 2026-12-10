# Coding standard: BARR-C:2018

The project follows the Barr Group **Embedded C Coding Standard, BARR-C:2018**.
Rule numbers below are that document's. Five tools check it, all inside the container:

| Tool | Config | What it checks | Runs |
|---|---|---|---|
| clang-format | `.clang-format` | Layout | On every save; `make format` / `make format-check` |
| clang-tidy | `.clang-tidy` | Naming, braces, magic numbers, switch/else, bug patterns | Live in the editor; `make tidy` |
| BARR-C checker | `scripts/barr_check.py` | BARR-C rules the other tools can't express | `make barr`, task *Lint: BARR-C rules* |
| cppcheck | `cppcheck-suppressions.txt` | General bugs and undefined behaviour | `make cppcheck` |
| Doxygen | `Doxyfile` | Every file, function, parameter, macro and type documented (2.2.h) | `make docs-check` |

`make lint` (task *Lint: all*) runs all five and fails on any finding. Run it before
every commit. A single line can be excused with a comment containing `barr-ignore` and
the reason.

## Rule coverage

✔ = checked automatically, ◐ = partly checked, ✎ = review by hand.

| Rule | Topic | How |
|---|---|---|
| 1.1.a | C99 | ✔ compiler `-std=gnu99` (GNU extensions only for avr-libc's ISR/asm macros, 1.1.c) |
| 1.1.c/d | Minimal extensions, no keyword renaming | ✎ |
| 1.2.a | Max 80 characters per line | ✔ clang-format |
| 1.3.a/b | Braces always, each on its own line | ✔ clang-format (`InsertBraces`, Allman) + clang-tidy |
| 1.4.a/b | Parentheses for precedence, around `&&`/`\|\|` operands | ◐ clang-tidy `readability-math-missing-parentheses`, gcc `-Wparentheses`; ✎ for `&&`/`\|\|` |
| 1.5 | Abbreviations table | ✎ keep one in `docs/` |
| 1.6.a | Every cast has a comment | ◐ barr_check (casts in code; casts inside macros are not checked) |
| 1.7.a/b | No `auto`, no `register` | ✔ barr_check |
| 1.7.c/d | Avoid `goto`, `continue` | ✔ barr_check |
| 1.8.a | `static` for module-private functions/variables | ◐ clang-tidy `misc-use-internal-linkage` |
| 1.8.b/c | `const`, `volatile` where appropriate | ◐ clang-tidy `misc-const-correctness`; ✎ `volatile` for ISR data |
| 2.1.a | `//` comments allowed | — |
| 2.1.b | Comments never contain `/*`, `//` or `\` | ✔ barr_check |
| 2.1.c | No commented-out code | ◐ barr_check (heuristic) |
| 2.2.a–g, i | Comment quality, WARNING/NOTE/TODO markers | ✎ |
| 2.2.h | Doxygen comments on modules and functions | ✔ Doxygen `docs-check` + barr_check `@file` |
| 3.1.a–m | Spaces | ✔ clang-format (one space before `(` only in function definitions, 3.1.j) |
| 3.2.a–d | Alignment, `#` in column 1 | ✔ clang-format |
| 3.3.a | One statement per line | ✔ clang-format |
| 3.3.b | Blank line around natural blocks | ✎ |
| 3.3.c | `/*** end of file ***/` at the end | ✔ barr_check |
| 3.4.a/b | 4-space indent, `case` labels aligned | ✔ clang-format |
| 3.5.a | No tab characters | ✔ clang-format (code) + barr_check (comments, strings) |
| 3.6.a/b | LF only, no non-printing characters | ✔ `.gitattributes`, editor, barr_check |
| 4.1.a–d | Module file names: lowercase, unique in 8 chars, not a std header, `main` in name | ✔ barr_check |
| 4.2.a | One header per source file | ✔ barr_check |
| 4.2.b | Include guard | ✔ barr_check |
| 4.2.c | No `extern` / no storage in headers | ✔ barr_check (heuristic) |
| 4.2.d | Public headers don't include private ones | ✎ |
| 4.3.a/b | One entity per file, section order | ✎ (follow the file templates) |
| 4.3.c | `foo.c` includes `foo.h` | ✔ barr_check |
| 4.3.d/f | No absolute include paths, no `#include "x.c"` | ✔ barr_check |
| 4.3.e | No unused includes | ◐ clang-tidy `misc-include-cleaner` is off: it misreads avr-libc headers |
| 5.1.a | Types lowercase, end in `_t` | ✔ clang-tidy |
| 5.1.b | struct/union/enum named via `typedef` | ✔ barr_check |
| 5.1.c | Public types prefixed with module name | ✔ barr_check |
| 5.2.a/b | Fixed-width types, no `short`/`long` | ✔ barr_check (`int main` excepted) |
| 5.2.c | `char` only for strings | ✎ |
| 5.3.a–c | No signed bit-fields, no bitwise ops on signed, no signed/unsigned mixing | ◐ clang-tidy `hicpp-signed-bitwise` (error), gcc `-Wsign-compare` |
| 5.4.a/b | Avoid floats; `f` suffix; no float equality | ◐ barr_check (float/double, suffix); gcc `-Wfloat-equal` not on |
| 5.5 | Padding / bit order in shared structs | ✎ |
| 5.6.a/b | `bool` for Booleans, no casts to bool | ◐ ✎ |
| 6.1.a–d | Function names: not keywords/stdlib, no `_`, ≤ 31 chars | ✔ barr_check |
| 6.1.e/f/g | Lowercase functions, UPPERCASE macros | ✔ clang-tidy + barr_check |
| 6.1.i | Public functions prefixed with module name | ✔ barr_check |
| 6.2.a | ≤ 100 lines per function | ✔ clang-tidy `readability-function-size` |
| 6.2.c | One exit point (preferred) | ✔ barr_check |
| 6.2.d/e | Prototype in header for public functions, private functions `static` | ◐ clang-tidy `misc-use-internal-linkage`, gcc `-Wmissing-prototypes` not on |
| 6.3 | Function-like macros | ✎ prefer `static inline` functions |
| 6.4 | Thread function names end in `_thread`/`_task` | ✎ |
| 6.5.b/c | ISR names end in `_isr`, ISRs `static` | **Adapted**: avr-libc `ISR()` naming (A2) |
| 7.1.a–d | Variable names: not keywords/stdlib, no `_`, ≤ 31 chars | ◐ barr_check (macros, types, functions, bools) |
| 7.1.e | ≥ 3 characters, loop counters too | ✔ clang-tidy |
| 7.1.f/h | Lowercase with underscores | ✔ clang-tidy |
| 7.1.j/k/l | `g_` globals, `p_` pointers, `pp_` pointer-to-pointer | ✔ clang-tidy |
| 7.1.m | `b_` Booleans (`gb_` if global) | ◐ barr_check (variables of type `bool`) |
| 7.1.n | `h_` handles | ✎ |
| 7.1.o | Prefix order `[g][p\|pp][b\|h]_` | ◐ clang-tidy + barr_check |
| 7.2.a/d | Initialize all variables, pointers to `NULL` | ✔ clang-tidy `cppcoreguidelines-init-variables` |
| 8.1.a | No comma in declarations | ✔ clang-tidy `readability-isolate-declaration` |
| 8.2.b | Nesting ≤ 2 | ◐ clang-tidy function-size nesting |
| 8.2.c | No assignment in `if` | ✔ clang-tidy `bugprone-assignment-in-if-condition` |
| 8.2.d | `else if` chains end with `else` | ✔ clang-tidy `hicpp-multiway-paths-covered` |
| 8.3.a | `break` aligned with its `case` | **Adapted**: `break` indented with the case body (A1) |
| 8.3.b | `switch` has `default` | ✔ clang-tidy |
| 8.3.c | Fall-through commented | ✔ gcc `-Wimplicit-fallthrough` (in `-Wextra`) |
| 8.4.a | No magic numbers in loops | ✔ clang-tidy `readability-magic-numbers` |
| 8.4.c | Infinite loop as `for (;;)` | ✔ barr_check |
| 8.4.d | Empty loop body has braces with a comment | ◐ clang-format braces; ✎ comment |
| 8.5.b | No `abort`, `exit`, `setjmp`, `longjmp` | ✔ barr_check |
| 8.6.a | Constant on the left of `==` | ✔ barr_check |

## Project adaptations to BARR-C:2018

Where a tool and the standard disagree, **the tool's behaviour is the project rule**.
These adaptations are deliberate and apply to all code in this repository:

| # | Rule | Project rule instead |
|---|---|---|
| A1 | 8.3.a `break` aligned with `case` | `break` is indented with the statements of its case, as clang-format writes it. |
| A2 | 6.5.b/c ISR names end in `_isr`, ISRs `static` | AVR interrupt handlers use avr-libc's `ISR(<vector>_vect)` macro, which fixes the name. SAM interrupt handlers must use the name from the Device Family Pack's vector table (`TC0_Handler`, `SysTick_Handler`) and cannot be `static`, because they replace a weak default. Keep the body short; move longer work into a `static` function named `<module>_..._isr()`. (clang-tidy's naming check does not know the SAM names yet: add `_Handler` to `FunctionIgnoredRegexp` in `.clang-tidy` with the first SAM handler.) |
| A3 | 5.2.a fixed-width types | `int main(void)` keeps `int`, as the C standard requires. |
| A4 | 1.1.a C99 | Compiled as `gnu99` (C99 plus the GNU extensions avr-libc's and CMSIS's headers need, 1.1.c). |
| A5 | 1.6.a comment on every cast | Casts inside macros (including avr-libc's register macros such as `PORTB`, and the Device Family Pack's `PORT_REGS` or CMSIS's `SysTick`) are not checked; document the cast once on the macro. |
| A6 | Layout details (3.1, 3.2, 3.4) | Whatever `.clang-format` produces is correct; never hand-format against it. |

If a future tool update changes its output, the new output becomes the rule after a
review, and this table is updated.

Two clang-tidy checks are off because every avr-libc, Device Family Pack and CMSIS
register access is a cast of a fixed address to a pointer (see `.clang-tidy`).

Vendor code from the packs (SAM startup and system files) is compiled as it is and
is not checked: it is not part of this repository.
