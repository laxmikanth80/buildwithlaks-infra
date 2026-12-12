#!/usr/bin/env bash
# Post the apply + verify result on the PR that produced this commit on main.
# Needs: GH_REPO, GH_TOKEN, SHA, RESULT (job.status), RUN_URL, VERIFY_REPORT
set -euo pipefail
PR=$(gh api "repos/$GH_REPO/commits/$SHA/pulls" --jq '.[0].number // empty')
if [ -z "$PR" ]; then echo "no PR for $SHA (direct push?), skipping"; exit 0; fi

if [ "$RESULT" = "success" ]; then title="### ✅ Applied and verified"
else title="### ❌ Apply or verification failed — check the run"; fi

out="$RUNNER_TEMP/apply-comment.md"
{
  echo "<!-- infra-apply -->"
  echo "$title"
  echo
  echo "Commit \`${SHA:0:7}\` · [workflow run]($RUN_URL)"
  echo
  if [ -f "$VERIFY_REPORT" ]; then grep -v '^### Post-apply' "$VERIFY_REPORT"; fi
} > "$out"

PR=$PR bash .github/scripts/post-comment.sh "<!-- infra-apply -->" "$out"
echo "commented on PR #$PR"
