FROM debian:13-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential gcc-arm-linux-gnueabihf bison flex swig \
    python3 python3-dev python3-setuptools libssl-dev libgnutls28-dev uuid-dev \
    device-tree-compiler qemu-system-arm dnsmasq-base iproute2 procps socat \
    && rm -rf /var/lib/apt/lists/*
