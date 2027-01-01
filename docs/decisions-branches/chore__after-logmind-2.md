## 2026-12-31 18:07 - Retire the skdd preset now that logmind 2.0 has none of its 3 checks

**Reasoning:** The preset required check-derived-docs, check-decisions, and check-links. logmind 2.0 has none of them, so a repository that gets the preset waits for good on checks that never report, and no pull request merges.

**Alternatives considered:** Require ci instead: not every repository has a job named ci, and --extra-check already adds one, Keep the name and apply baseline quietly: someone who asks for 3 checks should hear that they're gone

**Implications:**
- apply.sh refuses skdd and clud-bug-logmind before it calls GitHub, and names baseline
- A repository that still has the old ruleset applies baseline over it with --allow-weakening. The README has the order
- The rule that every ruleset has an administrator bypass is now stated here, because the spec it cited is being retired

---

