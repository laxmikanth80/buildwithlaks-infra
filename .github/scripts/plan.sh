#!/usr/bin/env bash
# Plan the Terragrunt units a pull request touches.
# Writes $OUT/comment.md (PR comment) and $OUT/<unit>.plan.json (read by the AI reviewer, CI-6).
# The AWS account ID is redacted everywhere: this repo is public.
set -uo pipefail
: "${PR:?set PR to the pull request number}"
OUT=${OUT:-$PWD/out}; mkdir -p "$OUT"
TMP=$(mktemp -d)                      # binary plans stay out of $OUT
export TG_NON_INTERACTIVE=true TF_IN_AUTOMATION=1

ACCT=$(aws sts get-caller-identity --query Account --output text) || exit 1
[ -n "${GITHUB_ACTIONS:-}" ] && echo "::add-mask::$ACCT"
redact() { sed "s/$ACCT/<ACCOUNT_ID>/g"; }

# 1. Which areas did the PR touch? Shared files affect everything.
AREAS=$(gh pr diff "$PR" --name-only | bash .github/scripts/changed-areas.sh) || exit 1

# 2. Units = folders under <area>/live that contain a terragrunt.hcl
UNITS=$(for a in $AREAS; do
  [ -d "$a/live" ] && find "$a/live" -name terragrunt.hcl -not -path '*/.terragrunt-cache/*'
done | xargs -r -n1 dirname | sort)

# Session units (<area>/session) are never applied by CI. They are still planned here as
# a dry run, so a broken session module fails this PR instead of the next session start.
# Only the count is shown: a session plan always says "create everything".
SESSION_UNITS=$(for a in $AREAS; do
  [ -d "$a/session" ] && find "$a/session" -name terragrunt.hcl -not -path '*/.terragrunt-cache/*'
done | xargs -r -n1 dirname | sort)

echo "<!-- infra-plan -->" > "$OUT/comment.md"
echo "### Terragrunt plan" >> "$OUT/comment.md"
if [ -z "$UNITS$SESSION_UNITS" ]; then
  echo "No Terragrunt units affected by this PR." >> "$OUT/comment.md"; exit 0
fi

# 3. Plan each unit
status=0
TABLE=$'| Unit | Result |\n|---|---|'
DETAILS=""
for u in $UNITS; do
  name=$(tr / _ <<<"$u"); plan="$TMP/$name.tfplan"
  echo "::group::plan $u"
  if (cd "$u" && terragrunt run --tf-forward-stdout -- plan -input=false -no-color -out="$plan") > "$TMP/$name.log" 2>&1; then
    (cd "$u" && terragrunt run --tf-forward-stdout -- show -json "$plan") 2>/dev/null | redact > "$OUT/$name.plan.json"
    result=$(jq -r '[.resource_changes[]?.change.actions]
      | "+\(map(select(index("create")))|length) ~\(map(select(. == ["update"]))|length) -\(map(select(index("delete")))|length)"' "$OUT/$name.plan.json")
    text=$(cd "$u" && terragrunt run --tf-forward-stdout -- show -no-color "$plan" 2>/dev/null | redact)
  else
    status=1; result="❌ plan failed"; text=$(redact < "$TMP/$name.log" | tail -n 60)
  fi
  redact < "$TMP/$name.log"
  echo "::endgroup::"
  TABLE+=$'\n'"| \`$u\` | $result |"
  DETAILS+=$'\n<details><summary>'"$u — $result"$'</summary>\n\n```\n'"${text:0:12000}"$'\n```\n</details>\n'
done

# 4. Dry-run each session unit: no saved plan, no plan.json (the AI reviewer skips it).
for u in $SESSION_UNITS; do
  name=$(tr / _ <<<"$u")
  echo "::group::dry-run $u"
  if [ -f "$u/.ci-validate-only" ]; then
    # Needs a live cluster to plan (see the marker file): check syntax, types, references.
    if (cd "$u" && terragrunt run --tf-forward-stdout -- validate -no-color) > "$TMP/$name.log" 2>&1; then
      result="🧪 validate ok (plan needs a live cluster: planned when a session starts)"
    else
      status=1; result="❌ validate failed"
      DETAILS+=$'\n<details><summary>'"$u — $result"$'</summary>\n\n```\n'"$(redact < "$TMP/$name.log" | tail -n 60)"$'\n```\n</details>\n'
    fi
  elif (cd "$u" && terragrunt run --tf-forward-stdout -- plan -input=false -no-color -lock=false) > "$TMP/$name.log" 2>&1; then
    counts=$(grep -oE 'Plan: [0-9]+ to add, [0-9]+ to change, [0-9]+ to destroy' "$TMP/$name.log" | tail -n1 | tr -dc '0-9 ' | awk '{print "+"$1" ~"$2" -"$3}')
    result="🧪 dry run ${counts:-ok} (session: applied only when a session starts)"
  else
    status=1; result="❌ dry run failed"
    DETAILS+=$'\n<details><summary>'"$u — $result"$'</summary>\n\n```\n'"$(redact < "$TMP/$name.log" | tail -n 60)"$'\n```\n</details>\n'
  fi
  redact < "$TMP/$name.log"
  echo "::endgroup::"
  TABLE+=$'\n'"| \`$u\` | $result |"
done

{ echo "$TABLE"; echo "$DETAILS"; echo "_+ add · ~ change · - destroy (a replace counts as both + and -)_"; } >> "$OUT/comment.md"
head -c 65000 "$OUT/comment.md" > "$TMP/c" && mv "$TMP/c" "$OUT/comment.md"   # GitHub comment limit
rm -rf "$TMP"
exit $status
