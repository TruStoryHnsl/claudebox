# claudebox

Sandboxed AI assistant instance manager — runs containerized Claude Code (and other agentic CLIs) inside an isolated Docker/Podman environment with controlled host access.

> Full README with architecture, philosophy, and quickstart is being authored. This file is a placeholder so the repo has something at the root while content is finalized.

## What it is

`claudebox` lets you spawn multiple parallel AI assistant sessions, each in its own container, with explicit allowlists for filesystem, network, and tool access. The motivation is simple: AI agents shouldn't have unfettered host access, and developers running multiple agents in parallel need cheap isolation so one agent can't clobber another's working tree.

## Status

Early — single-user deployment on the maintainer's machines. Not yet packaged for distribution.

## License

MIT — see [LICENSE](./LICENSE).
