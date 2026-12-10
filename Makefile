# Firmware for Microchip MCUs: 8-bit AVR (avr-gcc or MPLAB XC8) and 32-bit SAM / PIC32C
# Arm Cortex-M (arm-none-eabi-gcc or MPLAB XC32). Flash and debug via Atmel-ICE.
#
#   make                 build build/firmware.elf / .hex
#   (rebuilds automatically when project.mk changes)
#   make flash           program flash with the Atmel-ICE (interface from project.mk)
#   make gdbserver       start the GDB server on :4242 (VS Code "Debug" does this for you)
#   make fuses-read      AVR only: show the current fuses
#   make ocd-enable      AVR only: program OCDEN so on-chip debugging works
#   make format          reformat sources with clang-format (BARR-C layout)
#   make format-check    fail if anything is not formatted
#   make tidy            clang-tidy (BARR-C naming and safety checks)
#   make barr            BARR-C:2018 rules clang-format/clang-tidy can't check
#   make cppcheck        cppcheck static analysis (bugs, undefined behaviour)
#   make docs            Doxygen HTML in build/docs/html (warnings shown, not fatal)
#   make docs-check      Doxygen, failing on any warning (e.g. undocumented function)
#   make lint            format-check + tidy + barr + cppcheck + docs-check
#   make info            show target, compiler in use and its version
#   make size / clean
#
# The target lives in project.mk: ARCH (avr or sam), MCU, clock, compiler and probe.
# Change it with the VS Code task "Configure project" (or scripts/configure.sh).
# Architecture-specific rules are in mk/avr.mk and mk/sam.mk.
#
# Sources: src/*.c is shared, src/<ARCH>/*.c is built only for that architecture.

-include project.mk

ARCH       ?= avr
GDB_PORT   ?= 4242

TARGET   := firmware
BUILD    := build
SRCS     := $(wildcard src/*.c src/$(ARCH)/*.c)
OBJS     := $(SRCS:%.c=$(BUILD)/%.o)
HDRS     := $(wildcard src/*.h src/$(ARCH)/*.h include/*.h)

ifeq ($(filter $(ARCH),avr sam),)
  $(error ARCH in project.mk must be avr or sam, not '$(ARCH)')
endif
.DEFAULT_GOAL := all
include mk/$(ARCH).mk

.PHONY: all info flash gdbserver size clean compiler-check \
        format format-check tidy barr cppcheck lint docs docs-check docs-serve

all: info compile_commands.json $(BUILD)/$(TARGET).hex size

# Printed at the start of every build, so the log shows which compiler was used.
info:
	@echo "Target:   $(ARCH) $(MCU), F_CPU=$(F_CPU)  (project.mk)"
	@echo "Compiler: $(COMPILER) -> $(CC)"
	@if command -v "$(CC)" >/dev/null 2>&1; then "$(CC)" --version 2>&1 | head -n 1 | sed 's/^/          /'; \
	 else echo "          not installed (run 'Configure project' or the task 'Install MPLAB XC32/XC8')"; fi

$(BUILD)/%.o: %.c $(wildcard project.mk) | compiler-check
	@mkdir -p $(@D)
	$(CC) $(CFLAGS) -Isrc -Isrc/$(ARCH) -Iinclude -c $< -o $@

$(BUILD)/$(TARGET).elf: $(OBJS) $(VENDOR_OBJS)
	$(CC) $(LDFLAGS) $^ -o $@

$(BUILD)/$(TARGET).hex: $(BUILD)/$(TARGET).elf
	$(OBJCOPY) -O ihex $(HEX_FLAGS) $< $@

# ---- Code quality ----------------------------------------------------------
# compile_commands.json tells clang-tidy and VS Code IntelliSense the exact flags.
# Always uses the GCC flags from mk/<ARCH>.mk (clang understands them), also when
# building with XC8 or XC32.
compile_commands.json: $(SRCS) $(wildcard project.mk) Makefile mk/$(ARCH).mk
	@{ echo '['; sep=''; for f in $(SRCS); do \
	   printf '%s  {"directory": "%s", "file": "%s/%s", "command": "%s %s -Isrc -Isrc/$(ARCH) -Iinclude -c %s"}' \
	     "$$sep" "$(CURDIR)" "$(CURDIR)" "$$f" "$(LINT_CC)" "$(GCC_ARGS)" "$$f"; sep=$$(printf ',\n'); done; \
	   echo; echo ']'; } > $@

format:
	clang-format -i $(SRCS) $(HDRS)

format-check:
	clang-format --dry-run --Werror $(SRCS) $(HDRS)

tidy: compile_commands.json
	clang-tidy -p . --quiet $(SRCS)

barr:
	python3 -I scripts/barr_check.py $(SRCS) $(HDRS)

cppcheck:
	cppcheck $(CPPCHECK_ARGS) --std=c99 --enable=warning,style,portability,performance \
	  -DF_CPU=$(F_CPU) -Isrc -Isrc/$(ARCH) -Iinclude \
	  --suppress=missingIncludeSystem \
	  --suppressions-list=cppcheck-suppressions.txt --inline-suppr \
	  --template='{file}:{line}:{column}: {severity}: {message} [{id}]' \
	  --error-exitcode=1 --quiet $(SRCS)

# ---- Documentation ---------------------------------------------------------
DOCS_PORT ?= 8000
export DOXY_PROJECT_NAME   ?= $(notdir $(CURDIR))
export DOXY_PROJECT_NUMBER ?= $(shell git describe --tags --always --dirty 2>/dev/null)
export DOXY_MCU            := $(MCU)
export DOXY_MCU_DEFINE     := $(MCU_DEFINE)
export DOXY_F_CPU          := $(F_CPU)

docs:
	@mkdir -p $(BUILD)/docs
	DOXY_WARN_AS_ERROR=NO doxygen Doxyfile
	@echo "Docs: $(CURDIR)/$(BUILD)/docs/html/index.html  (task 'Docs: open in browser')"

docs-check:
	@mkdir -p $(BUILD)/docs
	DOXY_WARN_AS_ERROR=FAIL_ON_WARNINGS doxygen Doxyfile

docs-serve: docs
	python3 -u -m http.server $(DOCS_PORT) --bind 127.0.0.1 --directory $(BUILD)/docs/html

lint: format-check tidy barr cppcheck docs-check

clean:
	rm -rf $(BUILD) compile_commands.json
