# AVR project: build with avr-gcc (default) or XC8, flash and debug via Atmel-ICE.
#
#   make                 build build/firmware.elf / .hex
#   (rebuilds automatically when project.mk changes)
#   make flash           program flash with the Atmel-ICE (interface from project.mk)
#   make fuses-read      show the current fuses
#   make ocd-enable      program OCDEN so on-chip debugging works (keeps other fuse bits)
#   make gdbserver       start AVaRICE on :4242 (VS Code "Debug" does this for you)
#   make format          reformat sources with clang-format (BARR-C layout)
#   make format-check    fail if anything is not formatted
#   make tidy            clang-tidy (BARR-C naming and safety checks)
#   make barr            BARR-C:2018 rules clang-format/clang-tidy can't check
#   make cppcheck        cppcheck static analysis (bugs, undefined behaviour)
#   make docs            Doxygen HTML in build/docs/html (warnings shown, not fatal)
#   make docs-check      Doxygen, failing on any warning (e.g. undocumented function)
#   make lint            format-check + tidy + barr + cppcheck + docs-check
#   make test            unit tests on the PC (GoogleTest, tests/unit/)
#   make sim-test        run the firmware in simavr and check it (tests/sim/)
#   make sim             run the firmware in simavr for SIM_MS ms, print pin/UART events
#   make sim-gdb         simavr with a GDB server on :1234 ("Debug in simulator")
#   make size / clean
#   make EXTRA_CFLAGS=-Werror   build with extra compiler flags (CI uses -Werror)
#
# MCU, clock, compiler and interface live in project.mk. Change them with the VS Code
# task "Configure project" (or scripts/configure.sh). Defaults below apply if it is missing.

-include project.mk

MCU        ?= atmega640
F_CPU      ?= 16000000UL
INTERFACE  ?= jtag
PROBE      ?= atmelice
PROGRAMMER ?= atmelice
AVRDUDE_FLAGS ?=
GDB_PORT   ?= 4242
JTAG_CLOCK ?= 200khz
COMPILER   ?= gcc
EXTRA_CFLAGS ?=

TARGET   := firmware
BUILD    := build
SRCS     := $(wildcard src/*.c)
OBJS     := $(SRCS:src/%.c=$(BUILD)/%.o)

# XC8 is installed on demand into the /opt/microchip volume (scripts/install-xc8.sh)
XC8_CC ?= $(firstword $(shell command -v xc8-cc 2>/dev/null) /opt/microchip/xc8/current/bin/xc8-cc)

ifeq ($(COMPILER),xc8)
  CC      := $(XC8_CC)
  CFLAGS  := -mcpu=$(MCU) -DF_CPU=$(F_CPU) -O1 -g -Wall -std=c99 $(EXTRA_CFLAGS)
  LDFLAGS := -mcpu=$(MCU)
else
  CC      := avr-gcc
  CFLAGS  := -mmcu=$(MCU) -DF_CPU=$(F_CPU) -Og -g3 -Wall -Wextra -std=gnu99 \
             -ffunction-sections -fdata-sections $(EXTRA_CFLAGS)
  LDFLAGS := -mmcu=$(MCU) -Wl,--gc-sections -Wl,-Map=$(BUILD)/$(TARGET).map
endif

OBJCOPY := avr-objcopy
SIZE    := avr-size
AVRDUDE := avrdude -c $(PROGRAMMER) -p $(MCU) $(AVRDUDE_FLAGS)

.PHONY: test sim sim-test sim-gdb all flash fuses-read ocd-enable gdbserver size clean format format-check tidy barr cppcheck lint docs docs-check docs-serve

all: compile_commands.json $(BUILD)/$(TARGET).hex size

.PHONY: compiler-check
compiler-check:
ifeq ($(COMPILER),xc8)
	@[ -x "$(XC8_CC)" ] || { echo "XC8 is selected in project.mk but not installed."; \
	  echo "Run the task 'Install MPLAB XC8' (bash scripts/install-xc8.sh) or pick gcc in 'Configure project'."; exit 1; }
endif

$(BUILD)/%.o: src/%.c $(wildcard project.mk) | $(BUILD) compiler-check
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD)/$(TARGET).elf: $(OBJS)
	$(CC) $(LDFLAGS) $^ -o $@

$(BUILD)/$(TARGET).hex: $(BUILD)/$(TARGET).elf
	$(OBJCOPY) -O ihex -R .eeprom -R .fuse -R .lock -R .signature $< $@

$(BUILD):
	mkdir -p $@

size: $(BUILD)/$(TARGET).elf
	$(SIZE) --format=avr --mcu=$(MCU) $< 2>/dev/null || $(SIZE) $<

flash: $(BUILD)/$(TARGET).hex
	$(AVRDUDE) -U flash:w:$<:i

fuses-read:
	$(AVRDUDE) -U lfuse:r:-:h -U hfuse:r:-:h -U efuse:r:-:h

# OCDEN is bit 7 of the high fuse (0 = programmed). Reads hfuse, clears only that bit.
# Leaves JTAGEN as is (it must already be programmed for JTAG to work at all).
# Note: OCDEN raises power use; clear it again before shipping a product.
ocd-enable:
	@[ "$(INTERFACE)" = jtag ] || { echo "OCDEN only applies to JTAG parts"; exit 1; }
	@h=$$($(AVRDUDE) -q -q -U hfuse:r:-:h 2>/dev/null | tail -1); \
	 [ -n "$$h" ] || { echo "Could not read hfuse"; exit 1; }; \
	 n=$$(printf '0x%02x' $$(( h & 0x7f ))); \
	 echo "hfuse $$h -> $$n"; \
	 $(AVRDUDE) -U hfuse:w:$$n:m

AVARICE_jtag      := --jtag-bitrate $(JTAG_CLOCK)
AVARICE_pdi       := --pdi
AVARICE_debugwire := --debugwire

gdbserver: $(BUILD)/$(TARGET).elf
ifneq ($(PROBE),atmelice)
	@echo "Debugging needs the Atmel-ICE; $(PROBE) can only flash."; exit 1
else ifeq ($(filter $(INTERFACE),jtag pdi debugwire),)
	@echo "Debugging over $(INTERFACE) is not supported by AVaRICE; build and flash still work."; exit 1
else
	avarice --edbg $(AVARICE_$(INTERFACE)) --part $(MCU) :$(GDB_PORT)
endif

# ---- Code quality ----------------------------------------------------------
HDRS     := $(wildcard src/*.h include/*.h)
GCC_ARGS := -mmcu=$(MCU) -DF_CPU=$(F_CPU) -Og -std=gnu99 -Isrc

# compile_commands.json tells clang-tidy and VS Code IntelliSense the exact flags.
# Always uses avr-gcc flags (clang understands them), also when building with XC8.
compile_commands.json: $(SRCS) $(wildcard project.mk) Makefile
	@{ echo '['; sep=''; for f in $(SRCS); do \
	   printf '%s  {"directory": "%s", "file": "%s/%s", "command": "/usr/bin/avr-gcc $(GCC_ARGS) -c %s"}' \
	     "$$sep" "$(CURDIR)" "$(CURDIR)" "$$f" "$$f"; sep=$$(printf ',\n'); done; \
	   echo; echo ']'; } > $@

format:
	clang-format -i $(SRCS) $(HDRS)

format-check:
	clang-format --dry-run --Werror $(SRCS) $(HDRS)

tidy: compile_commands.json
	clang-tidy -p . --quiet $(SRCS)

CPPCHECK_MCU_DEF := $(shell echo '' | avr-gcc -mmcu=$(MCU) -dM -E - 2>/dev/null | sed -n 's/^\#define \(__AVR_[A-Za-z0-9]*__\) 1$$/\1/p' | grep -v -E '__AVR_(ARCH|HAVE|ERRATA|DEVICE|SFR|ISA|MEGA|TINY|XMEGA|ENHANCED|MUL|2_BYTE|3_BYTE|ASM|LIBC)' | head -1)

barr:
	python3 -I scripts/barr_check.py $(SRCS) $(HDRS)

cppcheck:
	cppcheck --platform=avr8 --std=c99 --enable=warning,style,portability,performance \
	  -D$(CPPCHECK_MCU_DEF) -DF_CPU=$(F_CPU) -I/usr/lib/avr/include -Isrc -Iinclude \
	  --suppress='*:/usr/lib/avr/*' --suppress=missingIncludeSystem \
	  --suppressions-list=cppcheck-suppressions.txt --inline-suppr \
	  --template='{file}:{line}:{column}: {severity}: {message} [{id}]' \
	  --error-exitcode=1 --quiet src

# ---- Documentation ---------------------------------------------------------
DOCS_PORT ?= 8000
export DOXY_PROJECT_NAME   ?= $(notdir $(CURDIR))
export DOXY_PROJECT_NUMBER ?= $(shell git describe --tags --always --dirty 2>/dev/null)
export DOXY_MCU            := $(MCU)
export DOXY_MCU_DEFINE     := $(CPPCHECK_MCU_DEF)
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

# ---- Unit tests on the PC (GoogleTest) ------------------------------------
# tests/unit/test_<module>.cpp tests src/<module>.c. Both are compiled with the PC's
# gcc/g++, so only modules without register access can be tested this way: keep
# logic in its own module (blink.c) and hardware access in thin drivers (led.c).
# AddressSanitizer and UBSan catch out-of-bounds access and undefined behaviour.
HOST_CC    ?= gcc
HOST_CXX   ?= g++
TEST_BUILD := $(BUILD)/test
UNIT_TESTS := $(wildcard tests/unit/test_*.cpp)
UNIT_SRCS  := $(patsubst tests/unit/test_%.cpp,src/%.c,$(UNIT_TESTS))
SANITIZE   ?= -fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer
HOST_FLAGS := -g -O1 -Wall -Wextra -Werror -Isrc -Iinclude -DUNIT_TEST $(SANITIZE)
UNIT_BIN   := $(TEST_BUILD)/unit_tests
GTEST_ARGS ?=

$(TEST_BUILD)/src/%.o: src/%.c | $(TEST_BUILD)/src
	$(HOST_CC) -std=c99 -Wconversion -Wsign-conversion $(HOST_FLAGS) -c $< -o $@

$(TEST_BUILD)/%.o: tests/unit/%.cpp $(wildcard src/*.h) | $(TEST_BUILD)/src
	$(HOST_CXX) -std=c++17 $(HOST_FLAGS) -c $< -o $@

$(UNIT_BIN): $(UNIT_TESTS:tests/unit/%.cpp=$(TEST_BUILD)/%.o) $(UNIT_SRCS:src/%.c=$(TEST_BUILD)/src/%.o)
	$(HOST_CXX) $(SANITIZE) $^ -lgtest -lgtest_main -pthread -o $@

$(TEST_BUILD)/src:
	mkdir -p $@

test: $(UNIT_BIN)
	$(UNIT_BIN) --gtest_output=xml:$(TEST_BUILD)/unit-tests.xml $(GTEST_ARGS)

# ---- Simulator (simavr) ----------------------------------------------------
# simavr has no ATmega640 core; the ATmega1280 is the same chip with more flash
# (same pins, peripherals, RAM and vector table), so it stands in for the 640.
SIM_MCU   ?= $(if $(filter atmega640,$(MCU)),atmega1280,$(MCU))
SIM_FREQ  := $(shell echo '$(F_CPU)' | sed 's/[uUlL]*$$//')
SIM_MS    ?= 3000
SIM_PINS  ?= B7
SIM_UARTS ?= 0
SIM_BUILD := $(BUILD)/sim
SIMRUN    := $(SIM_BUILD)/simrun
SIM_ENV   := SIMRUN=$(SIMRUN) FIRMWARE=$(BUILD)/$(TARGET).elf SIM_MCU=$(SIM_MCU) SIM_FREQ=$(SIM_FREQ)

$(SIMRUN): tests/sim/simrun.c | $(SIM_BUILD)
	$(HOST_CC) -std=gnu99 -O2 -Wall -Wextra -Werror -I/usr/include/simavr $< -lsimavr -o $@

$(SIM_BUILD):
	mkdir -p $@

sim: $(BUILD)/$(TARGET).elf $(SIMRUN)
	$(SIMRUN) -m $(SIM_MCU) -f $(SIM_FREQ) -t $(SIM_MS) $(SIM_PINS:%=-p %) $(SIM_UARTS:%=-u %) $<

sim-test: $(BUILD)/$(TARGET).elf $(SIMRUN)
	$(SIM_ENV) python3 -B -m unittest discover -v -s tests/sim -p 'test_*.py'

sim-gdb: $(BUILD)/$(TARGET).elf
	@echo "simavr: GDB server on :1234 for $(SIM_MCU) at $(SIM_FREQ) Hz (Ctrl+C to stop)"
	simavr -g -m $(SIM_MCU) -f $(SIM_FREQ) $<

clean:
	rm -rf $(BUILD) compile_commands.json
