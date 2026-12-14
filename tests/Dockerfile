# tests/Dockerfile: Ephemeral test and developer exploration sandbox for AI Automation Engineer Workstation
# NOTE: This image is strictly intended for automated CI verification (tests/verify_container.sh)
# and local developer interactive sandboxing (tests/sandbox.sh). It simulates a standard single-user
# Ubuntu workstation or cloud VM (e.g. AWS EC2 'ubuntu' with sudo) to test apt installations.
# UBUNTU_VERSION picks the release: 24.04 (default) or 22.04.
# It does NOT mount the host Docker socket (/var/run/docker.sock) and is NOT intended as a hardened production container runtime.

ARG UBUNTU_VERSION=24.04

# Stage 1: Build the high-performance Rust workstation binary using standard stable toolchain.
# A static musl build, the kind bootstrap.sh downloads, so it runs on every Ubuntu release
# (a glibc build from this Debian image needs a newer glibc than Ubuntu 22.04 has).
FROM rust:latest AS builder
WORKDIR /build
COPY Cargo.toml Cargo.lock ./
COPY crates ./crates
RUN target="$(uname -m)-unknown-linux-musl" \
    && rustup target add "$target" \
    && cargo build --release --target "$target" --bin workstation \
    && cp "target/$target/release/workstation" /build/workstation

# Stage 2: Ephemeral test sandbox on the chosen Ubuntu release
FROM ubuntu:${UBUNTU_VERSION}

# Avoid interactive prompts during base image setup
ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=Etc/UTC

# Install sudo and ca-certificates so testuser can run sudo apt-get
RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone && \
    apt-get update && apt-get install -y --no-install-recommends \
    sudo \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Create a regular non-root user 'testuser' with passwordless sudo (just like standard cloud/desktop Ubuntu user)
RUN useradd -m -s /bin/bash testuser && \
    echo "testuser ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

# Set working directory to testuser's home
WORKDIR /home/testuser

# Switch to non-root user
USER testuser

# Copy the repository into the user's home
COPY --chown=testuser:testuser . /home/testuser/ai-automation-engineer-workstation
RUN ln -s /home/testuser/ai-automation-engineer-workstation /home/testuser/dotfiles

WORKDIR /home/testuser/ai-automation-engineer-workstation

# Copy pre-compiled binary into user's local bin and target/release directory
RUN mkdir -p /home/testuser/.local/bin /home/testuser/ai-automation-engineer-workstation/target/release
COPY --from=builder --chown=testuser:testuser /build/workstation /home/testuser/.local/bin/workstation
COPY --from=builder --chown=testuser:testuser /build/workstation /home/testuser/ai-automation-engineer-workstation/target/release/workstation
RUN chmod +x /home/testuser/.local/bin/workstation /home/testuser/ai-automation-engineer-workstation/target/release/workstation

# Default command runs the test suite
CMD ["/bin/bash", "tests/verify_container.sh"]
