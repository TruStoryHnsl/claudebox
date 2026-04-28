# Contributing to claudebox

Thanks for taking the time. claudebox is a single-user tool that ended up public, so the contribution surface is small but the doors are open.

## Filing issues

Use the templates: [bug report](.github/ISSUE_TEMPLATE/bug_report.yml) or [feature request](.github/ISSUE_TEMPLATE/feature_request.yml). For open-ended questions ("is this the right tool for X?"), start a [Discussion](https://github.com/TruStoryHnsl/claudebox/discussions) instead.

What helps:

- Concrete repro steps. The exact `claudebox ...` invocation that broke. Copy-pasteable.
- Host OS, container engine + version (`docker --version` / `podman --version`), claudebox commit (`git rev-parse --short HEAD`).
- Relevant logs. Wrap them in triple-backtick fences.

What hurts:

- "It doesn't work" with no further detail.
- Screenshots of terminals when text would do.

## Pull requests

### Branch isolation

Branch off `main`. Never commit directly to `main`. Use a topic-branch name:

- `feat/<short-slug>` — new capability
- `fix/<short-slug>` — bug fix
- `refactor/<short-slug>` — internal cleanup
- `chore/<short-slug>` — tooling, dependencies, docs scaffolding
- `docs/<short-slug>` — documentation only

If multiple of you might pick similar slugs, add a short disambiguator (e.g. `feat/local-model-streaming-a3f9`).

### Conventional commits

Every commit message follows [Conventional Commits](https://www.conventionalcommits.org/):

```
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

Types and the SemVer bump they imply when shipped:

| Type | Bump | Example |
|---|---|---|
| `feat:` | minor | `feat: add hosts.conf hot reload` |
| `fix:` | patch | `fix: handle empty hosts.conf without crashing` |
| `feat!:` or `BREAKING CHANGE:` footer | major | `feat!: rename --rebuild to --build` |
| `docs:` | none | `docs: clarify Podman rootless setup` |
| `refactor:` | none | `refactor: extract instance-listing into helper` |
| `chore:` | none | `chore: bump base image to node:22.4-bookworm` |
| `ci:` | none | `ci: add shellcheck workflow` |
| `build:` | none | `build: drop fd-find from Dockerfile` |
| `perf:` | patch | `perf: parallelize hosts.conf model scan` |
| `test:` | none | `test: add bats coverage for kill_instance` |

Scopes are optional but useful for the bigger components: `feat(local-mode): ...`, `fix(attach-menu): ...`.

### What lands

PRs that lend themselves to "yes, that's a strict improvement and I can review it in one sitting" land fast. PRs that significantly change the security boundary, expand the tool's responsibility surface (auto-update? remote management? web UI?), or commit to dependencies beyond Bash + Docker/Podman + the base `node` image — those want a Discussion first so we can agree the shape is right before you spend time on the code.

### Test plan

Before opening a PR:

1. `claudebox --rebuild` from a clean checkout.
2. `claudebox` from a project directory — instance spawns, attach works.
3. `Ctrl+]` detaches, `claudebox list` shows the instance, `claudebox attach` reattaches.
4. `claudebox kill <#>` stops it cleanly.
5. If you touched the local-model path: `claudebox local`, scan completes, model picker works, instance starts with the right env vars.
6. Note which platforms you tested on (Linux+Docker, Linux+Podman, macOS Docker Desktop) in the PR description.

There's no automated test suite yet. If you want to add one, a `bats` suite covering the wrapper's pure-Bash helpers (`next_instance_name`, `get_uptime`, `kill_instance`'s number-to-name resolution) would be the natural starting point.

## Code style

Bash, not bashisms-everywhere. The wrapper already targets `bash` explicitly (`#!/usr/bin/env bash`) and uses `set -euo pipefail`. Keep that. Quote variable expansions, prefer `[[ ... ]]` over `[ ... ]` in this codebase, and shellcheck-clean is the bar.

## License

By contributing you agree your contributions are licensed under the MIT License (see [LICENSE](./LICENSE)).
