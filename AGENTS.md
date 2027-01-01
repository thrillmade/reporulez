# AGENTS.md

This is the canonical instruction file for AI coding agents working in this
repository. Tools that understand `AGENTS.md` (Cursor, Codex, Windsurf,
Claude Code, Cline, Continue, Aider, ...) read this file directly. Per-tool
files like `CLAUDE.md` or `.cursorrules` are stubs that point here so the
guidance lives in one place.

## How work lands here

Finished work goes into `dev`, through clud-bug. When a piece is finished and committed, `clud-bug review <commit>` prints the briefs. Send each one whole to its own `reviewer` agent, fix what blocks, push, open a pull request into `dev`, and run `clud-bug land <pull request>` once every check has finished. [clud-bug's review record](https://github.com/thrillmade/clud-bug/blob/main/docs/review-record.md) has the rest. Only the owner merges into `main`.

## Say why

A change that decides something says why, in `docs/decisions-branches/<branch>.md`: what was decided, the reason, what else was considered, and what follows from it. [logmind](https://logmind.dev) writes the entry:

```bash
logmind log --no-commit --no-interactive "what" -r "why" -a "what else was considered" -i "what follows"
```

Commit that file by name, with your own files. Without `--no-commit`, logmind commits every changed file in the folder. `logmind timeline --full` prints the history. `logmind log` also warns about links to `docs/timeline.md`, a page that's gone. Ignore those.

## Project Overview

`reporulez` ships opinionated GitHub **repository rulesets** for AI-driven
development. The installer (`bin/apply.sh`, a dry run unless `--apply`) tunes target-repo
settings (auto-merge, squash-only, delete-on-merge) and writes a ruleset that requires
PRs, blocks force pushes and default-branch deletions, enforces thread
resolution, and layers on a review gate depending on variant. There are 3 variants
— `baseline` (structural floor only), `clud-bug` (currently the same rules as
`baseline`), and `public-guard` (adds a required human code-owner approval)
— plus a `--human-review` flag. `bin/apply-org.sh` compares the org-level
presets (`rulesets/org-*.json`) with the live org rulesets, and applies one
only with `--apply`.
See `README.md` for the full design.

This repo has no ruleset of its own: the organization's rulesets cover it. clud-bug
checks that another agent reviewed the work before it lands, logmind writes the
decision log, and CI gates every PR on `ci`.

## Development Commands

```bash
# Validate ruleset JSON
jq . rulesets/*.json

# Syntax-check the installer
bash -n bin/apply.sh

# Compare a target repo with a preset. Dry run by default: writes nothing (settings,
# .github/dependabot.yml and ruleset alike). Same flags and exit codes as apply-org.sh:
# --apply writes only provable tightenings; --allow-weakening / --allow-bypass-removal
# permit their own kind. Every read comes first, so a failed read writes nothing.
# Never re-run it blind: the presets carry one bypass actor, live may carry more.
./bin/apply.sh <owner/repo> [baseline|clud-bug|public-guard] [--apply] [--allow-weakening] [--allow-bypass-removal] [--human-review]

# Compare an org-level preset with the live org. Dry run by default: writes nothing.
# --apply writes only a change it can show tightens (or creates a missing ruleset);
# --allow-weakening also permits a weakening, --allow-bypass-removal a removed or
# narrowed bypass actor; each flag permits only its own kind.
# Exit: 0 no difference or applied, 1 difference found (dry run), 2 refused or failed.
./bin/apply-org.sh <org> [org-baseline|org-default-protection|org-staging|org-ci-must-pass|org-no-delete-dev-main] [--apply] [--allow-weakening] [--allow-bypass-removal]

# Validate a ruleset's required fields before it is ever applied
./bin/validate-ruleset.sh rulesets/baseline.json

# The validator's own regression guard — run it before you push
bash tests/test-validate-ruleset.sh

# The org scripts' write paths, against a fake gh — run it before you push
bash tests/test-org-scripts.sh

# apply.sh's dry run, refusals and write order, against the same kind of fake gh
bash tests/test-apply-repo.sh

# The Dependabot target-branch check (needs PyYAML)
bash tests/test-check-dependabot-target.sh
```

`tests/test-validate-ruleset.sh` covers `bin/validate-ruleset.sh`.
`tests/test-org-scripts.sh` covers `bin/apply-org.sh`, `bin/ensure-dev-branch.sh`
and `bin/audit.sh`'s failed-read handling, with a fake `gh` that records every
call. `tests/test-apply-repo.sh` covers `bin/apply.sh` the same way. The
comparison both scripts use lives once, in `bin/ruleset-compare.sh`, which each
sources; a change to a *tightens / weakens / removes bypass* rule is made there.
No count or duration is
quoted here on purpose — run it and read the output.

## The `dev` branch

reporulez follows the same convention as every other thrillmade repo: **work
lands on `dev` first and reaches `main` in batches.** This is the
organisation's rule, not this repo's, and adopting it here is not a local
decision — the absence of a `dev` branch before 2026-08-24 was an omission,
not a deliberate single-branch design.

**Branch from `dev`, and open the pull request into `dev`.** The forge default
base is `main`, so set it by hand.

**Into `dev`: an independent adversarial review.** A different agent than the
one that wrote the change — a fresh context window on the same agent is not a
different agent. `clud-bug land` checks for the review: see
[How work lands here](#how-work-lands-here).

**Into `main`: a person.** An agent reports the batch ready and hands off.

## Contributor Setup

After cloning, contributors should:

1. **Install logmind** locally (CLI tool used to log decisions):
   ```bash
   brew install thrillmade/tap/logmind   # macOS + Linux; or: curl -fsSL https://logmind.dev/install.sh | bash
   ```

2. **Set up clud-bug**, which prints the review briefs and lands the work. It needs Node 22.12
   or later, 2 hooks in your own Claude settings, and a `reviewer` agent. Without the hooks, no
   review is saved, so `clud-bug land` refuses, but nothing stops a plain merge. [Its README](https://github.com/thrillmade/clud-bug#a-first-run)
   has the steps.
