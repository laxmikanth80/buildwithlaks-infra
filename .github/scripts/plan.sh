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
CHANGED=$(gh pr diff "$PR" --name-only) || exit 1
if grep -qE '^(common\.hcl|\.terraform-version|\.github/)' <<<"$CHANGED"; then
  AREAS=$(echo account; ls -d projects/*/ | sed 's#/$##')
else
  AREAS=$(grep -oE '^(account|projects/[^/]+)/' <<<"$CHANGED" | sed 's#/$##' | sort -u)
fi

# 2. Units = folders under <area>/live that contain a terragrunt.hcl
UNITS=$(for a in $AREAS; do
  [ -d "$a/live" ] && find "$a/live" -name terragrunt.hcl -not -path '*/.terragrunt-cache/*'
done | xargs -r -n1 dirname | sort)

echo "<!-- infra-plan -->" > "$OUT/comment.md"
echo "### Terragrunt plan" >> "$OUT/comment.md"
if [ -z "$UNITS" ]; then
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

{ echo "$TABLE"; echo "$DETAILS"; echo "_+ add · ~ change · - destroy (a replace counts as both + and -)_"; } >> "$OUT/comment.md"
head -c 65000 "$OUT/comment.md" > "$TMP/c" && mv "$TMP/c" "$OUT/comment.md"   # GitHub comment limit
rm -rf "$TMP"
exit $status
