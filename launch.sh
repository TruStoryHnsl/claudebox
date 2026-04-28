#!/usr/bin/env bash
#
# launch.sh — Build and run the Claude Code sandbox container
#
# Called by the `claudebox` wrapper. Builds the image if needed,
# then launches Claude Code with --dangerously-skip-permissions
# inside an isolated container.
#
# Works with both Docker (macOS) and Podman (Linux/orrion).
#
# All arguments are forwarded to `claude`, so:
#   claudebox                     → claude --dangerously-skip-permissions
#   claudebox -p "fix the bug"   → claude --dangerously-skip-permissions -p "fix the bug"
#   claudebox --resume            → claude --dangerously-skip-permissions --resume
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="$(pwd)"
IMAGE_NAME="claudebox"
CONTAINER_NAME="claudebox-$$"
# Resolve HOME to an absolute path for mount arguments
USER_HOME="$(eval echo ~)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[claudebox]${NC} $*"; }
warn()  { echo -e "${YELLOW}[claudebox]${NC} $*"; }
error() { echo -e "${RED}[claudebox]${NC} $*" >&2; }

# --- Detect container engine ---

if command -v podman &>/dev/null; then
    ENGINE=podman
elif command -v docker &>/dev/null; then
    ENGINE=docker
else
    error "No container engine found. Install Docker or Podman."
    echo ""
    echo "  macOS:  brew install --cask docker"
    echo "  Arch:   sudo pacman -S podman podman-docker"
    exit 1
fi

# --- Pre-flight checks ---

# Docker Desktop on macOS uses a user-level socket
if [ "$ENGINE" = "docker" ] && [ -z "${DOCKER_HOST:-}" ] && [ -S "$USER_HOME/.docker/run/docker.sock" ]; then
    export DOCKER_HOST="unix://$USER_HOME/.docker/run/docker.sock"
fi

# Podman doesn't need a daemon; Docker does
if [ "$ENGINE" = "docker" ] && ! docker info &>/dev/null 2>&1; then
    error "Docker daemon is not running. Start Docker Desktop first."
    exit 1
fi

# Check for Claude auth (subscription login stored in ~/.claude)
if [ ! -d "$USER_HOME/.claude" ]; then
    error "No ~/.claude directory found. Log in to Claude Code first:"
    echo "  Run: claude"
    echo "  Complete the browser login, then re-run claudebox."
    exit 1
fi

# --- Build image (only when missing or --rebuild flag) ---

REBUILD=false
for arg in "$@"; do
    if [ "$arg" = "--rebuild" ]; then
        REBUILD=true
    fi
done

# Strip --rebuild from args before passing to claude
CLAUDE_ARGS=()
for arg in "$@"; do
    if [ "$arg" != "--rebuild" ]; then
        CLAUDE_ARGS+=("$arg")
    fi
done

if [ "$REBUILD" = true ] || ! $ENGINE image inspect "$IMAGE_NAME" &>/dev/null; then
    info "Building sandbox image ($ENGINE)..."
    $ENGINE build -q -t "$IMAGE_NAME" "$SCRIPT_DIR"
    info "Image ready."
fi

# --- Prepare mount arguments ---

MOUNT_ARGS=(
    # Mount at identical host paths so Claude Code's path-based keys
    # (project settings, session history, conversation logs) match exactly
    -v "$WORK_DIR:$WORK_DIR"
    -v "$USER_HOME/.claude:$USER_HOME/.claude"
    -v "$USER_HOME/.claude.json:$USER_HOME/.claude.json"
)

# Mount SSH keys if they exist (read-only)
if [ -d "$USER_HOME/.ssh" ]; then
    MOUNT_ARGS+=(-v "$USER_HOME/.ssh:$USER_HOME/.ssh:ro")
fi

# Mount git config if it exists (read-only)
if [ -f "$USER_HOME/.gitconfig" ]; then
    MOUNT_ARGS+=(-v "$USER_HOME/.gitconfig:$USER_HOME/.gitconfig:ro")
fi

# --- Security arguments ---

SECURITY_ARGS=(
    --cap-drop=ALL
    --cap-add=CHOWN
    --cap-add=DAC_OVERRIDE
    --cap-add=FOWNER
    --cap-add=SETGID
    --cap-add=SETUID
    --security-opt=no-new-privileges:true
)

# Podman rootless needs --userns=keep-id to map host UID into container
if [ "$ENGINE" = "podman" ]; then
    SECURITY_ARGS+=(--userns=keep-id)
fi

# --- Launch ---

# Clean up container on exit
cleanup() { $ENGINE rm -f "$CONTAINER_NAME" &>/dev/null || true; }
trap cleanup EXIT

exec $ENGINE run -it --rm \
    --name "$CONTAINER_NAME" \
    "${MOUNT_ARGS[@]}" \
    "${SECURITY_ARGS[@]}" \
    -e "HOME=$USER_HOME" \
    -w "$WORK_DIR" \
    "$IMAGE_NAME" \
    claude --dangerously-skip-permissions "${CLAUDE_ARGS[@]+"${CLAUDE_ARGS[@]}"}"
