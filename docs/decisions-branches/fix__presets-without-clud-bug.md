← back to [docs/timeline.md](../timeline.md)

## 2026-12-25 19:55 - No preset requires the clud-bug-review check

**Reasoning:** The hosted app that posted it was turned off on 25 December 2026, so a repository that applied the `clud-bug` or `skdd` preset would never be able to merge again. clud-bug 2.0.0 reviews on the developer's machine and posts no check.

**Alternatives considered:** Delete the `clud-bug` preset, which now equals `baseline`: existing commands name it, so it stays until someone asks for it to go

**Implications:**
- A repository that already requires the check keeps it until its rule is changed; `apply.sh` calls that a weakening and asks for `--allow-weakening`
- `validate-ruleset.sh` still refuses the check without its app's id, for rules edited by hand

---

## 2026-12-25 20:08 - `--extra-check` works with every preset

**Reasoning:** It needed a preset that already had a status-check rule. With the dead check gone, only `skdd` has one, so the old `clud-bug` command stopped working and a repository had no way to drop that check and keep its own.

**Alternatives considered:** Keep the error and send people to `skdd`: that requires 3 logmind checks, which blocks every merge where logmind isn't installed

**Implications:**
- On a preset without the rule, it makes a strict one holding exactly the checks given
- A check kept this way comes back by name only, without any app id it was tied to

---
