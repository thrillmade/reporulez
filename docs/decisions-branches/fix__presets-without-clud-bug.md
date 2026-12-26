← back to [docs/timeline.md](../timeline.md)

## 2026-12-25 19:55 - No preset requires the clud-bug-review check

**Reasoning:** The hosted app that posted it was turned off on 25 December 2026, so a repository that applied the `clud-bug` or `skdd` preset would never be able to merge again. clud-bug 2.0.0 reviews on the developer's machine and posts no check.

**Alternatives considered:** Delete the `clud-bug` preset, which now equals `baseline`: existing commands name it, so it stays until someone asks for it to go

**Implications:**
- A repository that already requires the check keeps it until its rule is changed; `apply.sh` calls that a weakening and asks for `--allow-weakening`
- `validate-ruleset.sh` still refuses the check without its app's id, for rules edited by hand

---
