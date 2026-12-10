#!/usr/bin/env bash
# Apply the Terragrunt areas changed between two commits on main.
# Usage: BEFORE=<sha> AFTER=<sha> bash .github/scripts/apply.sh
set -euo pipefail
: "${BEFORE:?}" "${AFTER:?}"
export TG_NON_INTERACTIVE=true TF_IN_AUTOMATION=1

ACCT=$(aws sts get-caller-identity --query Account --output text)
[ -n "${GITHUB_ACTIONS:-}" ] && echo "::add-mask::$ACCT"

AREAS=$(git diff --name-only "$BEFORE" "$AFTER" | bash .github/scripts/changed-areas.sh)
echo "Areas to apply: $(echo $AREAS)"

for a in $AREAS; do
  if ! find "$a/live" -name terragrunt.hcl -not -path '*/.terragrunt-cache/*' 2>/dev/null | grep -q .; then
    echo "skip $a (no units)"; continue
  fi
  echo "::group::apply $a"
  (cd "$a/live" && terragrunt run --all -- apply -input=false -no-color -auto-approve)
  echo "::endgroup::"
  echo "- applied \`$a\`" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
done
