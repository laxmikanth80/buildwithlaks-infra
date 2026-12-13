#!/usr/bin/env bash
# Read changed file paths on stdin; print the Terragrunt areas affected, one per line.
# Shared files (common.hcl, .terraform-version, .github/) affect every area.
set -euo pipefail
CHANGED=$(cat)
if grep -qE '^(common\.hcl|\.terraform-version|\.github/)' <<<"$CHANGED"; then
  echo account
  find projects -mindepth 1 -maxdepth 1 -type d | sort
else
  grep -oE '^(account|projects/[^/]+)/' <<<"$CHANGED" | sed 's#/$##' | sort -u || true
fi
