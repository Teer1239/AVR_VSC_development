# 32-bit SAM / PIC32C (Arm Cortex-M): arm-none-eabi-gcc (default) or MPLAB XC32;
# flash and debug with OpenOCD over SWD (Atmel-ICE is a CMSIS-DAP probe).
# Included by the Makefile when project.mk says ARCH := sam.
#
# Device support comes from two CMSIS packs in /opt/microchip/packs, installed by
# scripts/configure.sh (scripts/install-pack.sh):
#   DFP_DIR    Microchip Device Family Pack, device folder: include/, gcc/, xc32/
#   CMSIS_DIR  ARM.CMSIS core headers (core_cm0plus.h, ...)

ifeq ($(DFP_DIR),)
  $(error project.mk has no DFP_DIR. Run the task "Configure project" for your SAM device)
endif
ifeq ($(filter $(COMPILER),gcc xc32),)
  $(error COMPILER for SAM must be gcc or xc32, not '$(COMPILER)'; run "Configure project")
endif

DEVICE      := $(patsubst at%,%,$(MCU))
DEVICE_UC   := $(shell echo '$(DEVICE)' | tr 'a-z' 'A-Z')
MCU_DEFINE  := __$(DEVICE_UC)__
ARM_FLAGS   := -mcpu=$(CPU) -mthumb $(FPU_FLAGS)
PACK_INCS   := -isystem $(DFP_DIR)/include -isystem $(CMSIS_DIR)
WARN_FLAGS  := -Wall -Wextra

# XC32 is installed on demand into the /opt/microchip volume (scripts/install-xc32.sh)
XC32_BIN ?= $(patsubst %/xc32-gcc,%,$(firstword $(shell command -v xc32-gcc 2>/dev/null) \
              /opt/microchip/xc32/current/bin/xc32-gcc))

ifeq ($(COMPILER),xc32)
  # -mdfp makes XC32 use the pack's headers, linker script and startup code.
  CC      := $(XC32_BIN)/xc32-gcc
  CFLAGS  := -mprocessor=AT$(DEVICE_UC) -mdfp=$(DFP_DIR) -isystem $(CMSIS_DIR) \
             -DF_CPU=$(F_CPU) -O1 -g $(WARN_FLAGS) -std=gnu99 \
             -ffunction-sections -fdata-sections
  LDFLAGS := -mprocessor=AT$(DEVICE_UC) -mdfp=$(DFP_DIR) \
             -Wl,--gc-sections -Wl,-Map=$(BUILD)/$(TARGET).map
  OBJCOPY := $(XC32_BIN)/xc32-objcopy
  SIZE    := $(XC32_BIN)/xc32-size
else
  # The pack's gcc/ folder has the linker script, startup and system files for GCC.
  CC      := arm-none-eabi-gcc
  CFLAGS  := $(ARM_FLAGS) -D$(MCU_DEFINE) $(PACK_INCS) -DF_CPU=$(F_CPU) \
             -Og -g3 $(WARN_FLAGS) -std=gnu99 -ffunction-sections -fdata-sections
  LDFLAGS := $(ARM_FLAGS) -T$(DFP_DIR)/gcc/gcc/$(DEVICE)_flash.ld \
             --specs=nano.specs \
             -Wl,--gc-sections -Wl,-Map=$(BUILD)/$(TARGET).map
  OBJCOPY := arm-none-eabi-objcopy
  SIZE    := arm-none-eabi-size
  VENDOR_SRCS := gcc/gcc/startup_$(DEVICE).c gcc/system_$(DEVICE).c
  VENDOR_OBJS := $(VENDOR_SRCS:%.c=$(BUILD)/dfp/%.o)
endif

HEX_FLAGS :=

# Vendor files from the pack: compiled as they are, not linted.
$(BUILD)/dfp/%.o: $(DFP_DIR)/%.c $(wildcard project.mk) | compiler-check
	@mkdir -p $(@D)
	$(CC) $(filter-out $(WARN_FLAGS),$(CFLAGS)) -c $< -o $@

compiler-check:
	@[ -f "$(DFP_DIR)/include/$(DEVICE).h" ] || { echo "Device pack for $(MCU) not found in $(DFP_DIR)."; \
	  echo "Run the task 'Configure project' again; it installs missing packs."; exit 1; }
ifeq ($(COMPILER),xc32)
	@[ -x "$(CC)" ] || { echo "XC32 is selected in project.mk but not installed."; \
	  echo "Run the task 'Install MPLAB XC32' (bash scripts/install-xc32.sh) or pick gcc in 'Configure project'."; exit 1; }
endif

size: $(BUILD)/$(TARGET).elf
	$(SIZE) $<

# ---- Flash and debug: OpenOCD + CMSIS-DAP (Atmel-ICE) over SWD -------------
# The target script (at91samdXX.cfg, atsame5x.cfg, atsamv.cfg) sets a safe SWD clock.
OPENOCD := openocd -f interface/cmsis-dap.cfg -c "transport select swd" \
           -f target/$(OPENOCD_TARGET)

flash: $(BUILD)/$(TARGET).elf
	$(OPENOCD) -c "program $< verify reset exit"

gdbserver: $(BUILD)/$(TARGET).elf
ifneq ($(PROBE),atmelice)
	@echo "Debugging SAM devices needs the Atmel-ICE (probe atmelice)."; exit 1
else
	$(OPENOCD) -c "gdb_port $(GDB_PORT)" -c "tcl_port disabled" -c "telnet_port disabled"
endif

# ---- Lint and docs settings (used by the Makefile) -------------------------
LINT_CC  := /usr/bin/arm-none-eabi-gcc
GCC_ARGS := $(ARM_FLAGS) -D$(MCU_DEFINE) -DF_CPU=$(F_CPU) -Og -std=gnu99 $(PACK_INCS)

CPPCHECK_ARGS := --platform=arm32-wchar_t4 -D$(MCU_DEFINE) -D__GNUC__ -D__ARM_ARCH \
                 -I$(DFP_DIR)/include -I$(CMSIS_DIR) \
                 --suppress='*:$(DFP_DIR)/*' --suppress='*:$(CMSIS_DIR)/*'
