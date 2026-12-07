FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        avarice \
        avr-libc \
        avrdude \
        binutils-avr \
        build-essential \
        ca-certificates \
        clang-format \
        clang-tidy \
        cppcheck \
        doxygen \
        gcc-avr \
        gdb-avr \
        git \
        graphviz \
        make \
        python3 \
        usbutils \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*
