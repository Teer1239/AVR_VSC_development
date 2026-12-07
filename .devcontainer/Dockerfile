# Ubuntu 26.04 LTS ("resolute"): avr-gcc 14, avr-libc 2.2, clang-format/clang-tidy 21.
FROM mcr.microsoft.com/devcontainers/base:resolute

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
        jq \
        make \
        python3 \
        usbutils \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*
