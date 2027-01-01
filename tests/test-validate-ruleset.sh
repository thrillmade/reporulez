#!/usr/bin/env bash
# Fixture-driven regression suite for bin/validate-ruleset.sh (reporulez#68).
#
# This repo ships no test framework (AGENTS.md: "There is no test suite" —
# `test.yml` lints syntax, it does not exercise behavior). This script fills
# that gap for validate-ruleset.sh specifically: it is the acceptance test
# the mutation pass in the PR description runs against, and it is the thing
# `.github/workflows/test.yml` now invokes so a future regression breaks CI,
# not just a human's local run.
#
# Usage: tests/test-validate-ruleset.sh
# Exit: 0 if every case matches its expected exit code and output, 1 otherwise.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
VALIDATOR="$REPO_ROOT/bin/validate-ruleset.sh"
FIXTURES="$SCRIPT_DIR/fixtures"

PASS=0
FAIL=0

# assert_case <name> <expected_exit> <grep_pattern|-> -- <cmd...>
# Runs the command, checks the exit code, and (if a pattern was given)
# greps combined stdout+stderr for it. Never lets a failing `bin/*.sh`
# under `set -e` kill this runner: `|| true` on the capture.
assert_case() {
  local name="$1" expected_exit="$2" pattern="$3"
  shift 3
  local output exit_code
  output="$("$@" 2>&1)"
  exit_code=$?

  local ok=1
  if [[ "$exit_code" -ne "$expected_exit" ]]; then
    ok=0
    echo "FAIL: $name -- expected exit $expected_exit, got $exit_code"
    echo "  output: $output"
  fi
  if [[ "$pattern" != "-" ]] && ! grep -qF -- "$pattern" <<< "$output"; then
    ok=0
    echo "FAIL: $name -- output did not contain: $pattern"
    echo "  output: $output"
  fi

  if [[ "$ok" -eq 1 ]]; then
    PASS=$((PASS + 1))
  else
    FAIL=$((FAIL + 1))
  fi
}

# --- valid inputs: exit 0, no violation lines --------------------------

assert_case "valid-full fixture passes" 0 \
  "is valid" \
  "$VALIDATOR" "$FIXTURES/valid-full.json"

assert_case "repo admin bypass without OrganizationAdmin, no deletion rule, is not flagged" 0 \
  "is valid" \
  "$VALIDATOR" "$FIXTURES/partial-role-bypass-safe.json"
# partial-role-bypass-safe.json HAS a deletion rule (RepositoryRole admin
# only, no OrganizationAdmin) -- see the bypass-defeats-deletion-restriction
# section below for why that combination is still safe under this check.

# Every SHIPPED ruleset must itself pass the validator (reporulez PR #69,
# panel finding 1). Before this loop, only org-baseline.json had an explicit
# case here -- baseline.json / clud-bug.json / public-guard.json
# were never exercised. That gap is exactly how admin-bypass-required shipped
# in the same PR as three rulesets that fail it outright: apply.sh's own
# flagless Quickstart default (baseline) POSTs rulesets/baseline.json's
# bypass_actors unmodified, and nothing here would have caught the
# collision. Loop over every file under rulesets/ rather than naming them,
# so a FUTURE variant added without a qualifying admin bypass fails this
# test too, not just the ones that exist today.
for f in "$REPO_ROOT"/rulesets/*.json; do
  assert_case "$(basename "$f") (shipped ruleset) passes the validator" 0 \
    "is valid" \
    "$VALIDATOR" "$f"
done

# No shipped preset may require clud-bug-review: the hosted App that posted it
# was turned off on 2026-12-25, so requiring it blocks every merge.
for f in "$REPO_ROOT"/rulesets/*.json; do
  assert_case "$(basename "$f") does not require clud-bug-review" 1 "false" \
    jq -e 'any(.rules[].parameters.required_status_checks[]?; .context == "clud-bug-review")' "$f"
done

# org-baseline.json carries OrganizationAdmin first on its bypass list (it
# also carries RepositoryRole entries, as the live ruleset does), and keeps
# OrganizationAdmin ON PURPOSE (reporulez PR #69 panel, pass 2): it is the
# org-WIDE floor apply-org.sh advertises as protecting "EVERY
# repo in the org... including repos created in the future," and
# OrganizationAdmin is the only bypass GitHub documents as PROVABLY covering
# every org owner on every repo, present and future, unconditionally.
# RepositoryRole admin (id=5) alone rests on an assumption this script's own
# header comment calls "an ASSUMPTION, not a citation" (does ruleset bypass
# matching use a user's assigned role or their effective permission) -- the
# wrong bypass to pick for a default that must hold on a repo nobody has
# configured yet. This was reverted from a prior swap to RepositoryRole
# admin made ONLY to satisfy this check when it was still ERROR severity;
# now that it is WARNING, that swap had no justification left. Pinned two
# ways so either a hand-edit of the JSON or a future re-swap is caught:
assert_case "org-baseline.json's bypass warns (still carries OrganizationAdmin, on purpose)" 0 \
  "⚠ [bypass-defeats-deletion-restriction]" \
  "$VALIDATOR" "$REPO_ROOT/rulesets/org-baseline.json"

ORG_BASELINE_BYPASS_TYPE="$(jq -r '.bypass_actors[0].actor_type' "$REPO_ROOT/rulesets/org-baseline.json")"
if [[ "$ORG_BASELINE_BYPASS_TYPE" == "OrganizationAdmin" ]]; then
  PASS=$((PASS + 1))
else
  echo "FAIL: rulesets/org-baseline.json's bypass_actors[0].actor_type is \"$ORG_BASELINE_BYPASS_TYPE\", expected \"OrganizationAdmin\" -- see the comment above this check for why"
  FAIL=$((FAIL + 1))
fi

assert_case "stdin mode ('-') works" 0 \
  "is valid" \
  bash -c "cat '$FIXTURES/valid-full.json' | '$VALIDATOR' -"

# --- integration-id-pin -------------------------------------------------

assert_case "missing integration_id on clud-bug-review is flagged" 1 \
  "[integration-id-pin]" \
  "$VALIDATOR" "$FIXTURES/missing-integration-id.json"

assert_case "wrong integration_id on clud-bug-review is flagged" 1 \
  "expected 3944857" \
  "$VALIDATOR" "$FIXTURES/wrong-integration-id.json"

assert_case "unpinned plain Actions checks do not trip integration-id-pin" 0 \
  "is valid" \
  "$VALIDATOR" "$FIXTURES/preset-with-checks.json"
# preset-with-checks.json carries the Repository admin bypass, so it is fully
# valid standalone -- not just "doesn't trip integration-id-pin while still
# failing something else". The cases above (missing/wrong pin) assert the
# check fires when it should; this asserts no false positive on a preset that
# requires checks with no App id.

# --- admin-bypass-required ----------------------------------------------

assert_case "empty bypass_actors is flagged" 1 \
  "[admin-bypass-required]" \
  "$VALIDATOR" "$FIXTURES/missing-bypass.json"

assert_case "omitted bypass_actors key is flagged (not a jq crash)" 1 \
  "[admin-bypass-required]" \
  "$VALIDATOR" "$FIXTURES/no-bypass-actors-key.json"

# The one exception: a ruleset whose every rule is `deletion` gates no commit,
# push or merge, so it cannot lock anyone out of ordinary work and needs no
# bypass. The org's live `no-delete-dev-main` is this shape. The exception is
# exactly that narrow: add one merge-gating rule, add `non_fast_forward`
# (missing-bypass.json above), or carry no rules at all, and the check fires.
assert_case "deletion-only ruleset with no bypass passes admin-bypass-required" 0 \
  "is valid" \
  "$VALIDATOR" "$FIXTURES/deletion-only-no-bypass.json"

assert_case "deletion + pull_request with no bypass is still flagged" 1 \
  "[admin-bypass-required]" \
  "$VALIDATOR" "$FIXTURES/deletion-and-pull-request-no-bypass.json"

assert_case "a ruleset with no rules and no bypass is still flagged" 1 \
  "[admin-bypass-required]" \
  "$VALIDATOR" "$FIXTURES/empty-rules-no-bypass.json"

# The exemption holds only for a WELL-FORMED deletion-only ruleset: `rules` a
# non-empty array whose every element is an object with `type` exactly
# `deletion`. Every other shape is not exempt -- flagged (exit 1), or, where
# the shape breaks the checks themselves, refused as unreadable (exit 2).
assert_case "two deletion rules and no bypass is exempt" 0 \
  "is valid" \
  "$VALIDATOR" "$FIXTURES/two-deletion-rules-no-bypass.json"
for shape in rules-object-deletion deletion-capitalised deletion-and-untyped rules-missing; do
  assert_case "malformed deletion-only shape '$shape' is not exempt" 1 \
    "[admin-bypass-required]" \
    "$VALIDATOR" "$FIXTURES/$shape-no-bypass.json"
done
for shape in rules-string deletion-element-not-object; do
  assert_case "malformed deletion-only shape '$shape' is not exempt (unreadable, exit 2)" 2 \
    "validation logic failed" \
    "$VALIDATOR" "$FIXTURES/$shape-no-bypass.json"
done

assert_case "org-no-delete-dev-main.json (captured from live, no bypass) passes" 0 \
  "is valid" \
  "$VALIDATOR" "$REPO_ROOT/rulesets/org-no-delete-dev-main.json"

# An admin bypass in `pull_request` mode counts: the admin still gets past the
# rule through a pull request, so there is no lock-out. The org's live
# `org-staging` ruleset is this shape. Any other mode (`exempt`) does not.
assert_case "admin bypass in pull_request mode satisfies admin-bypass-required" 0 \
  "is valid" \
  "$VALIDATOR" "$FIXTURES/admin-bypass-pull-request-mode.json"

assert_case "admin bypass in exempt mode does not satisfy admin-bypass-required" 1 \
  "[admin-bypass-required]" \
  "$VALIDATOR" "$FIXTURES/admin-bypass-exempt-mode.json"

# A pull_request-mode OrganizationAdmin cannot delete past a deletion rule, so
# the deletion advisory must stay quiet on it.
PR_MODE_OUTPUT="$("$VALIDATOR" "$FIXTURES/admin-bypass-pull-request-mode.json" 2>&1)"
if grep -qF "[bypass-defeats-deletion-restriction]" <<< "$PR_MODE_OUTPUT"; then
  echo "FAIL: bypass-defeats-deletion-restriction fired on a pull_request-mode OrganizationAdmin bypass"
  FAIL=$((FAIL + 1))
else
  PASS=$((PASS + 1))
fi

# --- bypass-defeats-deletion-restriction (this repo's own rule, WARNING) -
#
# bypass-defeats-deletion.json is not a hypothetical: its bypass_actors and
# rules are copied field-for-field from the LIVE `org-staging` ruleset on
# thrillmade/agent-skills (read via `gh api repos/thrillmade/agent-skills
# /rulesets/<id>`, read-only, while building this check) -- the actual
# incident this rule exists for. This is the control test the task asked
# for: a known-non-zero case, not just a hand-built fixture the check was
# fitted to.
#
# reporulez PR #69 panel, pass 2: this check's original message claimed an
# admin-only bypass on a deletion rule "protects nobody who could otherwise
# have deleted the branch." That claim is false -- deleting a branch
# requires only write access, not admin, so an admin-only bypass still
# restricts every Write-/Maintain-role holder who isn't also admin-level.
# Since admin-bypass-required makes every ruleset that does more than block
# deletion carry an admin bypass,
# every conformant ruleset with a deletion rule necessarily has
# exactly the shape this check flags -- hard-failing on it blocked every
# conformant ruleset it was pointed at. The check is now WARNING severity
# (exit 0, printed, does not block apply), and its message no longer claims
# the rule protects nobody.

assert_case "bypass covering repo admin + OrganizationAdmin on a deletion rule warns, does not block (real incident shape)" 0 \
  "⚠ [bypass-defeats-deletion-restriction]" \
  "$VALIDATOR" "$FIXTURES/bypass-defeats-deletion.json"

# The false "protects nobody" claim must not reappear. Separate from the
# case above because assert_case only supports one positive substring per
# call, and this is a negative assertion.
BYPASS_WARN_OUTPUT="$("$VALIDATOR" "$FIXTURES/bypass-defeats-deletion.json" 2>&1)"
if grep -qF "protects nobody" <<< "$BYPASS_WARN_OUTPUT"; then
  echo "FAIL: bypass-defeats-deletion-restriction message still claims the rule \"protects nobody\" -- false: deleting a branch requires only write access, not admin"
  FAIL=$((FAIL + 1))
else
  PASS=$((PASS + 1))
fi

assert_case "deletion rule with only admin bypass is not flagged" 0 \
  "is valid" \
  "$VALIDATOR" "$FIXTURES/valid-full.json"

# reporulez PR #69 panel finding 3 (pass 1): the check used to require BOTH
# RepositoryRole admin AND OrganizationAdmin before firing, which under-fired
# -- an OrganizationAdmin-only always-bypass on a deletion rule passed clean,
# and that was this repo's OWN shipped rulesets/org-baseline.json. GitHub
# gives every org owner admin access to every repo in the org unconditionally
# (cited in the script's header comment), so OrganizationAdmin alone is
# already enough to trigger the warning; RepositoryRole admin need not
# co-occur.

assert_case "OrganizationAdmin bypass ALONE (no RepositoryRole admin) on a deletion rule warns, does not block" 0 \
  "⚠ [bypass-defeats-deletion-restriction]" \
  "$VALIDATOR" "$FIXTURES/orgadmin-only-defeats-deletion.json"
# This is the exact shape rulesets/org-baseline.json ships with (see the
# loop above, which passes because the warning doesn't block) -- it excuses
# every org owner, a population GitHub documents as provably admin-level on
# every repo in the org, unconditionally.

assert_case "OrganizationAdmin bypass without a deletion rule at all is not flagged" 0 \
  "is valid" \
  "$VALIDATOR" "$FIXTURES/orgadmin-no-deletion-rule-safe.json"
# Control for the "and a deletion rule is present" half of the condition --
# without this case, a mutation that drops the deletion-rule check entirely
# (firing on OrganizationAdmin alone regardless of rules) would go
# undetected.

# --- severity mixing: a WARNING must never block, and must never inflate
# the ERROR count an exit-1 caller relies on -------------------------------

assert_case "a real ERROR still blocks (exit 1) even when this WARNING also fires alongside it" 1 \
  "1 violation(s) found" \
  "$VALIDATOR" "$FIXTURES/error-with-deletion-warning.json"
# error-with-deletion-warning.json carries both an unpinned clud-bug-review
# context (integration-id-pin, ERROR) and an OrganizationAdmin bypass on a
# deletion rule (bypass-defeats-deletion-restriction, WARNING). Pins that
# the exit code and the summary count are driven by ERROR_COUNT, not the
# total violation count (which would read "2 violation(s)") -- a WARNING
# riding alongside a real ERROR must not be counted as blocking on its own,
# and must not silently vanish from the count either.

# --- multiple violations at once ----------------------------------------

assert_case "multiple violations are all reported, count line is correct" 1 \
  "2 violation(s) found" \
  "$VALIDATOR" "$FIXTURES/multi-violation.json"

# --- input errors: exit 2, never 0 (bar: "must ERROR, not pass") -------

assert_case "nonexistent file path errors (exit 2), not a silent pass" 2 \
  "-" \
  "$VALIDATOR" "$FIXTURES/does-not-exist.json"

assert_case "malformed JSON errors (exit 2), not a silent pass" 2 \
  "not valid JSON" \
  "$VALIDATOR" "$FIXTURES/malformed.json"

assert_case "empty stdin errors (exit 2), not a silent pass" 2 \
  "-" \
  bash -c "printf '' | '$VALIDATOR' -"

assert_case "no arguments at all errors (exit 2), not a silent pass" 2 \
  "-" \
  "$VALIDATOR"

# Exit 1 means "violations found, printed above" and nothing else. An
# unexpected failure -- here mktemp fails before any check runs, which under
# `set -e` alone exited 1 with no output -- exits 2 with a message. The
# fixture has a real violation, so a silent 1 here would be a lie twice over.
BADBIN="$(mktemp -d)"
printf '#!/usr/bin/env bash\nexit 1\n' > "$BADBIN/mktemp"; chmod +x "$BADBIN/mktemp"
assert_case "an unexpected internal failure exits 2 with a message, never a silent 1" 2 \
  "failed unexpectedly (exit 1) -- nothing was validated" \
  env PATH="$BADBIN:$PATH" "$VALIDATOR" "$FIXTURES/missing-bypass.json"
rm -rf "$BADBIN"

# Exactly one JSON document. Two of them used to print a violation line per
# document, hit an arithmetic error on a two-line count, and end "valid".
BAD="$FIXTURES/missing-bypass.json"; GOOD="$FIXTURES/valid-full.json"
MULTI="$(mktemp -d)"
cat "$BAD" "$BAD" > "$MULTI/bad-bad.json"
cat "$GOOD" "$BAD" > "$MULTI/good-bad.json"
cat "$BAD" "$GOOD" > "$MULTI/bad-good.json"
{ cat "$GOOD"; echo 'garbage'; } > "$MULTI/doc-garbage.json"
for f in bad-bad good-bad bad-good doc-garbage; do
  assert_case "two-document input '$f' exits 2" 2 "-" "$VALIDATOR" "$MULTI/$f.json"
  want="nothing was validated"; [[ "$f" != doc-garbage ]] || want="not valid JSON"
  assert_case "two-document input '$f' says why" 2 "$want" "$VALIDATOR" "$MULTI/$f.json"
  out="$("$VALIDATOR" "$MULTI/$f.json" 2>&1)"
  if grep -q "is valid" <<< "$out"; then FAIL=$((FAIL + 1)); echo "FAIL: '$f' printed 'valid': $out"; else PASS=$((PASS + 1)); fi
done
rm -rf "$MULTI"

# A count that is not a single non-negative integer is never "no violations".
REAL_JQ="$(command -v jq)"
SHIM="$(mktemp -d)"
cat > "$SHIM/jq" <<SHIM_JQ
#!/usr/bin/env bash
case "\$*" in *'select(.severity == "error")'*) printf '1\n1\n'; exit 0 ;; esac
exec "$REAL_JQ" "\$@"
SHIM_JQ
chmod +x "$SHIM/jq"
assert_case "a two-line error count exits 2, never valid" 2 \
  "could not count violations" \
  env PATH="$SHIM:$PATH" "$VALIDATOR" "$FIXTURES/missing-bypass.json"
rm -rf "$SHIM"

# --help prints the whole usage text, exit codes included.
assert_case "--help prints the exit-code contract in full" 0 \
  "it exits 1 ONLY after printing at least one" \
  "$VALIDATOR" --help

echo
echo "$PASS passed, $FAIL failed."
[[ "$FAIL" -eq 0 ]]
