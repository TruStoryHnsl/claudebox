# claudebox

Sandboxed instance manager for Claude Code (and other agentic CLIs) running inside Docker or Podman, one container per session.

## What it is

`claudebox` is a Bash wrapper that spawns containerized AI assistant sessions on demand. Each session is its own short-lived container with:

- The current working directory bind-mounted at the same path inside the container (so Claude Code's path-keyed session history matches the host)
- Read-only mounts for `~/.ssh` and `~/.gitconfig`
- Either the host's `~/.claude` auth (Anthropic API path) or a clean throwaway `~/.claude` plus `ANTHROPIC_BASE_URL` pointing at a local Ollama (local-model path)
- All Linux capabilities dropped except the five needed by `node`-image Claude Code to operate (`CHOWN`, `DAC_OVERRIDE`, `FOWNER`, `SETGID`, `SETUID`) and `no-new-privileges`
- A label-based registry so multiple instances can be listed, attached, and killed by name or number

The wrapper handles instance naming (`claudebox-1`, `claudebox-2`, ...), attach/detach via `Ctrl+]`, an interactive Ollama model picker that scans configured hosts, and fall-through arg forwarding to `claude` itself (`--resume`, `-p`, etc.).

There's also a `docker-compose.yml` for the single-instance case and a `.devcontainer/devcontainer.json` for VS Code Dev Containers integration. The `claudebox` script is the primary entry point.

## Why

I run a lot of parallel AI sessions. On any given day there's an iOS build session, a Windows build session, a backend bugfix session, and a docs-cleanup session all going at once — each wanting to read files, run tools, and commit. The cost of one of them clobbering another's working tree is hours of token budget cleaning up regressions that should never have existed. That cost happens often enough that "give the agent the whole machine" stopped being acceptable.

I also want to run agents on local Ollama models for cheap iteration without burning subscription tokens, and on the occasional throwaway directory where I don't want to think about what the agent might touch.

So: cheap, opinionated isolation. Each session in its own container. Mounts are explicit, capabilities are dropped, and the wrapper is short enough to read in one sitting. It's not a security boundary against malicious code — it's a sandbox boundary against an agent that wandered out of its lane.

This sits next to [orrchestrator](https://github.com/TruStoryHnsl/orrchestrator), which is the hypervisor for those parallel sessions. orrchestrator decides what runs; claudebox decides what each one is allowed to touch.

## Architecture

```
                      host machine
  +-----------------------------------------------------+
  |                                                     |
  |  $ claudebox                  $ claudebox local     |
  |        |                            |               |
  |        v                            v               |
  |  +---------------+         +-------------------+    |
  |  |  claudebox    |         |  hosts.conf scan  |    |
  |  |  Bash wrapper |         |  (Ollama hosts)   |    |
  |  +-------+-------+         +---------+---------+    |
  |          |                           |              |
  |          | docker/podman run ...     |              |
  |          v                           v              |
  |  +-------------------------------------------+      |
  |  | claudebox-N container (one per session)   |      |
  |  |                                           |      |
  |  |  - claude --dangerously-skip-permissions  |      |
  |  |  - cap-drop=ALL + 5 needed caps           |      |
  |  |  - no-new-privileges                      |      |
  |  |  - bind: $WORK_DIR -> $WORK_DIR           |      |
  |  |  - bind: ~/.claude  (or empty for local)  |      |
  |  |  - bind: ~/.ssh:ro, ~/.gitconfig:ro       |      |
  |  |  - label: claudebox=true                  |      |
  |  +-------------------------------------------+      |
  |          ^         ^                                |
  |          |         |                                |
  |          | attach  | attach                         |
  |       Ctrl+]    new term window                     |
  +-----------------------------------------------------+
```

| Component | Purpose |
|---|---|
| `claudebox` | Bash entry point. Detects Docker vs Podman, builds image lazily, spawns / lists / attaches / kills instances, picks Ollama models. |
| `Dockerfile` | `node:22-bookworm` + Claude Code globally + git/curl/ripgrep/python3/build-essential. Runs as the base image's `node` user (UID 1000) — deliberately not host-UID matched; the UID gap is part of the boundary. |
| `launch.sh` | Older single-shot launcher. Kept for the simple `docker run`-equivalent path; the `claudebox` wrapper supersedes it for multi-instance use. |
| `docker-compose.yml` | Single-instance Compose definition for users who prefer `docker compose run --rm claudebox`. |
| `.devcontainer/devcontainer.json` | VS Code Dev Containers shim — same image, same caps, mounted `~/.claude` / `~/.ssh` / `~/.gitconfig`. |
| `hosts.conf` | Newline-delimited `name url` list of Ollama hosts the local-model picker scans for available models. Auto-created on first `claudebox local`. |

### Instance lifecycle

1. `claudebox` builds the image if missing.
2. Starts a detached container labeled `claudebox=true` named `claudebox-N` (auto-incrementing, or whatever `--name` says).
3. Attaches stdin/stdout to it with detach keys remapped to `Ctrl+]` so `Ctrl+C` still reaches Claude.
4. `Ctrl+]` detaches but leaves the container running. `claudebox attach` lists running instances and reattaches.
5. `/exit` or `Ctrl+C` inside Claude exits the process — the container is `--rm` so it goes away on exit.
6. `claudebox kill <N|name>` stops a backgrounded instance.

### Local-model mode

`claudebox local` reads `hosts.conf`, hits each host's `/api/tags` endpoint with a 2s timeout, presents a unified model picker, and starts the container with:

- `ANTHROPIC_BASE_URL` set to the chosen Ollama host (rewritten to `host.docker.internal` when local, with `--add-host=host.docker.internal:host-gateway` so the container can reach the host's loopback)
- `ANTHROPIC_AUTH_TOKEN=ollama` and a blank `ANTHROPIC_API_KEY`
- A throwaway empty `~/.claude` mounted in (so the host's stored OAuth doesn't override the env vars)

This is the path I use for cheap iteration and for sessions where I want to keep API spend at zero.

## Quickstart

```bash
git clone https://github.com/TruStoryHnsl/claudebox.git
cd claudebox

# put the wrapper somewhere on PATH
ln -s "$PWD/claudebox" ~/.local/bin/claudebox

# log into Claude Code on the host first (claudebox mounts ~/.claude into the container)
claude   # complete browser login if you haven't already

# then, from any project directory:
cd ~/projects/some-thing
claudebox                              # new instance, attaches
# Ctrl+] to detach (instance stays running)

claudebox list                         # see running instances
claudebox attach                       # interactive picker
claudebox kill 2                       # stop instance #2

# local-model variants
claudebox local                        # pick from configured Ollama hosts
claudebox local safe                   # local model, no --dangerously-skip-permissions

# pass-through
claudebox --resume
claudebox -p "fix the failing test in src/foo.rs"

# rebuild image after a Claude Code update
claudebox --rebuild
```

Configure additional Ollama hosts by editing `hosts.conf`:

```
# claudebox Ollama hosts
# Format: name url
localhost http://localhost:11434
some-other-box http://192.168.1.42:11434
```

## Features

- Multi-instance management: spawn, list, attach, kill, name. Numeric and string targets both work.
- Docker and Podman both supported. Auto-detects the engine; rootless Podman gets `--userns=keep-id`.
- Capability-dropped containers (`cap-drop=ALL` + minimum needed) with `no-new-privileges`.
- Anthropic API path (mounts host `~/.claude` auth) and local-Ollama path (clean `~/.claude`, env-var-driven base URL).
- Interactive Ollama model picker that scans multiple hosts in parallel and shows model + size.
- macOS support: detects Docker Desktop's user-level socket, uses `osascript` to open new Terminal windows for additional instances. Linux support: opens new windows in alacritty / foot / kitty / gnome-terminal.
- Ctrl+] detach so `Ctrl+C` still works inside Claude.
- VS Code Dev Containers config for IDE users.
- `--rebuild` flag to force a fresh image after Claude Code releases a new version.
- Works on a fresh machine without state — first `claudebox` call builds the image, subsequent calls reuse it.

## Status

Single-user tool that I ship to my own machines. Tested daily on:

- CachyOS (orrion, Linux, Podman)
- Ubuntu 24.04 (mbp15, Linux, Docker)
- macOS (orrpheus, M1 Pro, Docker Desktop)

Public scope, MIT licensed, no CI yet. The `claudebox` script is the supported entry point; `launch.sh` and `docker-compose.yml` work for their narrower cases but get less attention.

Not yet supported / open questions:

- Windows host support (the wrapper assumes a POSIX shell; WSL2 should work but isn't tested)
- Hardening beyond the current cap-drop set (no seccomp profile, no AppArmor profile, no read-only rootfs)
- Network egress allowlists (the container is on the default bridge and can reach the internet; that's intentional for now)
- A first-class allowlist file for filesystem mounts beyond the working directory
- Other agentic CLIs (Gemini CLI, GitHub Copilot CLI, etc.) — the architecture supports them but only Claude Code is wired up today

If you want to use this and one of those gaps blocks you, open an issue.

## Related projects

- [orrchestrator](https://github.com/TruStoryHnsl/orrchestrator) — the hypervisor that drives multiple parallel AI coding sessions. claudebox is the per-session sandbox; orrchestrator is the multi-session conductor.
- [concord](https://github.com/TruStoryHnsl/concord) — self-hosted Matrix-based chat platform; same workspace, same "I want this without the hosted control plane" philosophy.

## License

MIT — see [LICENSE](./LICENSE).
