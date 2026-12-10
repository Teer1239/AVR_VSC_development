# Ubuntu 26.04 LTS ("resolute"): avr-gcc 14, avr-libc 2.2, clang-format/clang-tidy 21.
# 8-bit AVR: avr-gcc, avrdude, AVaRICE. 32-bit SAM (Arm Cortex-M): arm-none-eabi-gcc,
# OpenOCD, gdb-multiarch. MPLAB XC8/XC32 and device packs are installed on demand
# into the /opt/microchip volume, never into the image.
# Node.js + npm: needed by the Claude Code dev container feature (it fails on Ubuntu
# 26.04 when only node is present) and by scripts/install-debug-statusbar.sh.
FROM mcr.microsoft.com/devcontainers/base:resolute

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        avarice \
        avr-libc \
        avrdude \
        binutils-arm-none-eabi \
        binutils-avr \
        build-essential \
        ca-certificates \
        clang-format \
        clang-tidy \
        cppcheck \
        curl \
        doxygen \
        gcc-arm-none-eabi \
        gcc-avr \
        gdb-avr \
        gdb-multiarch \
        git \
        graphviz \
        jq \
        libhidapi-libusb0 \
        libnewlib-arm-none-eabi \
        make \
        nodejs \
        npm \
        openocd \
        python3 \
        usbutils \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Ubuntu's OpenOCD talks to HID probes such as the Atmel-ICE through /dev/hidraw*,
# which the container does not get. avrdude and AVaRICE use the libusb flavour of
# hidapi over /dev/bus/usb instead, so run OpenOCD with that one too (same API).
RUN mkdir -p /usr/local/lib/openocd-hidapi-libusb \
    && ln -s "$(dpkg -L libhidapi-libusb0 | grep '/libhidapi-libusb\.so\.0$')" \
        /usr/local/lib/openocd-hidapi-libusb/libhidapi-hidraw.so.0 \
    && printf '%s\n' '#!/bin/sh' \
        '# Use hidapi over libusb (see .devcontainer/Dockerfile).' \
        'LD_LIBRARY_PATH=/usr/local/lib/openocd-hidapi-libusb${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH} exec /usr/bin/openocd "$@"' \
        > /usr/local/bin/openocd \
    && chmod 755 /usr/local/bin/openocd
