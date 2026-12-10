# 8-bit AVR: avr-gcc (default) or MPLAB XC8; flash with avrdude, debug with AVaRICE.
# Included by the Makefile when project.mk says ARCH := avr (or has no ARCH).

MCU        ?= atmega640
F_CPU      ?= 16000000UL
INTERFACE  ?= jtag
PROBE      ?= atmelice
PROGRAMMER ?= atmelice
AVRDUDE_FLAGS ?=
JTAG_CLOCK ?= 200khz
COMPILER   ?= gcc

ifeq ($(filter $(COMPILER),gcc xc8),)
  $(error COMPILER for AVR must be gcc or xc8, not '$(COMPILER)'; run "Configure project")
endif

# XC8 is installed on demand into the /opt/microchip volume (scripts/install-xc8.sh)
XC8_CC ?= $(firstword $(shell command -v xc8-cc 2>/dev/null) /opt/microchip/xc8/current/bin/xc8-cc)

ifeq ($(COMPILER),xc8)
  CC      := $(XC8_CC)
  CFLAGS  := -mcpu=$(MCU) -DF_CPU=$(F_CPU) -O1 -g -Wall -std=c99
  LDFLAGS := -mcpu=$(MCU)
else
  CC      := avr-gcc
  CFLAGS  := -mmcu=$(MCU) -DF_CPU=$(F_CPU) -Og -g3 -Wall -Wextra -std=gnu99 \
             -ffunction-sections -fdata-sections
  LDFLAGS := -mmcu=$(MCU) -Wl,--gc-sections -Wl,-Map=$(BUILD)/$(TARGET).map
endif

OBJCOPY   := avr-objcopy
HEX_FLAGS := -R .eeprom -R .fuse -R .lock -R .signature
AVRDUDE   := avrdude -c $(PROGRAMMER) -p $(MCU) $(AVRDUDE_FLAGS)

compiler-check:
ifeq ($(COMPILER),xc8)
	@[ -x "$(XC8_CC)" ] || { echo "XC8 is selected in project.mk but not installed."; \
	  echo "Run the task 'Install MPLAB XC8' (bash scripts/install-xc8.sh) or pick gcc in 'Configure project'."; exit 1; }
endif

size: $(BUILD)/$(TARGET).elf
	avr-size --format=avr --mcu=$(MCU) $< 2>/dev/null || avr-size $<

flash: $(BUILD)/$(TARGET).hex
	$(AVRDUDE) -U flash:w:$<:i

.PHONY: fuses-read ocd-enable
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

# ---- Lint and docs settings (used by the Makefile) -------------------------
LINT_CC  := /usr/bin/avr-gcc
GCC_ARGS := -mmcu=$(MCU) -DF_CPU=$(F_CPU) -Og -std=gnu99

MCU_DEFINE := $(shell echo '' | avr-gcc -mmcu=$(MCU) -dM -E - 2>/dev/null | sed -n 's/^\#define \(__AVR_[A-Za-z0-9]*__\) 1$$/\1/p' | grep -v -E '__AVR_(ARCH|HAVE|ERRATA|DEVICE|SFR|ISA|MEGA|TINY|XMEGA|ENHANCED|MUL|2_BYTE|3_BYTE|ASM|LIBC)' | head -1)

CPPCHECK_ARGS := --platform=avr8 -D$(MCU_DEFINE) -I/usr/lib/avr/include \
                 --suppress='*:/usr/lib/avr/*'
