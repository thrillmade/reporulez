← back to [docs/timeline.md](../timeline.md)

## 2026-12-23 23:36 - The weekly clud-bug updater is gone

**Reasoning:** It installs whatever clud-bug calls latest. clud-bug 2.0.0 is a different, much smaller tool, so an automatic jump to it would break this repo. Its last 4 weekly runs also failed

**Alternatives considered:** Pin the version and keep the workflow: it would still run every week to do nothing

**Implications:**
- clud-bug's version changes here by hand, in the pull request that switches this repo to 2.0.0

---

