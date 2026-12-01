FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

ARG GODOT_VERSION=4.7.2
ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        unzip \
        zip \
        git \
        git-lfs \
        python3 \
        python3-venv \
        libfontconfig1 \
        libx11-6 \
        libxcursor1 \
        libxinerama1 \
        libxrandr2 \
        libxi6 \
        libgl1 \
        libpulse0 \
        libudev1 \
        libwayland-client0 \
        libxkbcommon0 \
        libdbus-1-3 \
    && (apt-get install -y --no-install-recommends libasound2t64 || apt-get install -y --no-install-recommends libasound2) \
    && rm -rf /var/lib/apt/lists/*

# Keep the pinned font builder isolated from the system Python installation.
RUN python3 -m venv /opt/null-room-font-tools \
    && /opt/null-room-font-tools/bin/pip install --no-cache-dir --disable-pip-version-check fonttools==4.63.0 \
    && chown -R vscode:vscode /opt/null-room-font-tools

# Install the same Godot version used by the repository's existing CircleCI jobs.
RUN mkdir -p /tmp/godot-install \
    && curl -fL --retry 3 --retry-delay 5 \
        "https://github.com/godotengine/godot/releases/download/$GODOT_VERSION-stable/Godot_v$GODOT_VERSION-stable_linux.x86_64.zip" \
        -o /tmp/godot-install/godot.zip \
    && unzip -q /tmp/godot-install/godot.zip -d /tmp/godot-install \
    && install -m 0755 /tmp/godot-install/Godot_v$GODOT_VERSION-stable_linux.x86_64 /usr/local/bin/godot \
    && rm -rf /tmp/godot-install
