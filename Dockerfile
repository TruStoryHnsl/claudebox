# Claude Code Dev Container
# Provides an isolated sandbox for Claude Code development
FROM node:22-bookworm

# Avoid prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

# Install system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    curl \
    wget \
    jq \
    sudo \
    zsh \
    ripgrep \
    fd-find \
    python3 \
    python3-pip \
    python3-venv \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

# Install Claude Code globally
RUN npm install -g @anthropic-ai/claude-code@latest

# Reuse the existing 'node' user (UID/GID 1000) from the base image
# Deliberately NOT matching host UID — this IS the sandbox boundary
RUN echo "node ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers.d/node \
    && chmod 0440 /etc/sudoers.d/node

# Configure git defaults
RUN su node -c 'git config --global init.defaultBranch main' \
    && su node -c 'git config --global core.editor "vi"'

USER node

# Container launches Claude Code — the container IS the sandbox
CMD ["claude", "--dangerously-skip-permissions"]
