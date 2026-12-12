#!/usr/bin/env bash
# Create, or update in place, the PR comment that starts with a marker.
# Usage: post-comment.sh "<!-- marker -->" file.md        (needs GH_REPO, GH_TOKEN, PR)
set -euo pipefail
marker=$1 file=$2
[ -f "$file" ] || { echo "no $file, nothing to post"; exit 0; }
id=$(gh api "repos/$GH_REPO/issues/$PR/comments" --paginate \
       --jq ".[] | select(.body | startswith(\"$marker\")) | .id" | tail -n1)
if [ -n "$id" ]; then
  gh api -X PATCH "repos/$GH_REPO/issues/comments/$id" -F body=@"$file" > /dev/null
else
  gh pr comment "$PR" --body-file "$file"
fi
