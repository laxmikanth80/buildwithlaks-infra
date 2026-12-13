#!/usr/bin/env bash
# After apply: prove AWS now matches the code.
#  1. Re-plan every unit in the applied areas with -detailed-exitcode:
#       0 = no differences, 2 = differences remain, anything else = the plan failed.
#  2. If the portfolio project was applied, smoke-test the live site.
set -uo pipefail
: "${AREAS_FILE:?}"
export TG_NON_INTERACTIVE=true TF_IN_AUTOMATION=1 TG_NO_COLOR=true
status=0
report() { echo "$1"; echo "$1" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; echo "$1" >> "${VERIFY_REPORT:-/dev/null}"; }

report "### Post-apply verification"
while read -r a; do
  while read -r u; do
    echo "::group::verify $u"
    # </dev/null: terragrunt must not read the loop's stdin, or it would swallow the remaining units
    (cd "$u" && terragrunt run -- plan -input=false -no-color -detailed-exitcode) </dev/null
    rc=$?
    echo "::endgroup::"
    case $rc in
      0) report "- ✅ \`$u\`: AWS matches the code" ;;
      2) report "- ❌ \`$u\`: differences remain after apply"; status=1 ;;
      *) report "- ❌ \`$u\`: verification plan failed (exit $rc)"; status=1 ;;
    esac
  done < <(find "$a/live" -name terragrunt.hcl -not -path '*/.terragrunt-cache/*' -exec dirname {} \; | sort)
done < "$AREAS_FILE"

check() {  # url expected_http_status — retries because CloudFront changes take minutes
  local got=""
  for _ in 1 2 3 4 5; do
    got=$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "$1")
    [ "$got" = "$2" ] && break
    sleep 30
  done
  if [ "$got" = "$2" ]; then report "- ✅ $1 → $got"; else report "- ❌ $1 → $got (expected $2)"; status=1; fi
}

if grep -qx 'projects/portfolio' "$AREAS_FILE"; then
  domain=$(sed -nE 's/^[[:space:]]*domain[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' common.hcl)
  report "#### Smoke test: $domain"
  check "https://$domain/" 200
  check "https://www.$domain/" 301
  check "http://$domain/" 301
fi
exit $status
