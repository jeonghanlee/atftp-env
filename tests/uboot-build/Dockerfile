FROM debian:13-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential gcc-multilib bison flex swig bc git ca-certificates \
    python3 python3-dev python3-setuptools python3-pyelftools python3-yaml \
    libssl-dev libgnutls28-dev uuid-dev libncurses-dev device-tree-compiler \
    && rm -rf /var/lib/apt/lists/*
