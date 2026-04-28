<!--
Conventional commits required: feat / fix / docs / refactor / chore / ci / build / perf / test.
Branch off main with a topic-branch name (feat/..., fix/..., chore/...) — never commit directly to main.
-->

## Summary

<!-- What does this PR change, and why? One paragraph or bullet list. -->

## Test plan

- [ ] Built the image fresh: `claudebox --rebuild`
- [ ] Spawned an instance from a project directory: `claudebox`
- [ ] Detach + reattach worked: `Ctrl+]`, then `claudebox attach`
- [ ] Listed instances: `claudebox list`
- [ ] Killed by name and by number: `claudebox kill <name>` / `claudebox kill <#>`
- [ ] Local-model path still picks correctly (if touched): `claudebox local`
- [ ] Tested on Linux + Docker / Linux + Podman / macOS Docker Desktop (whichever you have — note which)

## Breaking changes

<!-- List any change that requires users to rebuild the image, edit hosts.conf,
re-login to Claude, or change how they invoke `claudebox`. If none, write "None." -->

## Related issues

<!-- "Fixes #123" / "Refs #456" / "None." -->
