← back to [docs/timeline.md](../timeline.md)

## 2026-12-30 23:20 - clud-bug 2.0.0 checks reviews here, and logmind's generated pages and bots are gone

**Reasoning:** clud-bug 2.0.0 checks that another agent reviewed a change before it lands on dev. check-derived-docs failed a pull request until docs/timeline.md was made again by hand. check-derived-docs and check-links downloaded logmind on every run. check-decisions didn't, and it only looked for a changed decision file; clud-bug's first brief now asks for a missing reason on a change with 20 or more lines outside docs. logmind's weekly updater reads its version from 2 of the deleted workflows, so once this reaches main it could only skip, and its notice says to run logmind init, the command that installed those workflows. The old clud-bug command, commit hook, settings file, and 4 skills all came with its install, and only that install read them

**Alternatives considered:** Keep the pages and their check: a generated file to remake on each branch that adds a decision, Keep the decision check: clud-bug's reviewer asks why when a change has no entry, Keep 3 of the old skills as general review advice: the new clud-bug adds no skills, and the reviewer role has its own instructions

**Implications:**
- logmind timeline --full prints the history from the decision files, which all stay
- Nothing here checks the links between docs until a check of our own does
- Decision files still link to docs/timeline.md, new ones included, and logmind log warns about those links. They stay as they are
- A change to bin, rulesets, templates, or tests takes 2 reviewers, as the settings file says, and so does a change to the checks themselves
- The rulesets and scripts are unchanged: the skdd preset still requires logmind's 3 checks on the repositories it is applied to

---

