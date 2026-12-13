#!/usr/bin/env bash
# Install a CLI from a GitHub release, verified against the release's checksum file.
# Usage: install-release.sh <owner/repo> <tag> <asset> <checksums-file> <binary>
# Needs GH_TOKEN (gh CLI). The binary goes to /usr/local/bin.
set -euo pipefail
repo=$1 tag=$2 asset=$3 sums=$4 bin=$5
dir=$(mktemp -d)
gh release download "$tag" -R "$repo" -p "$asset" -p "$sums" -D "$dir"
(cd "$dir" && sha256sum -c "$sums" --ignore-missing)   # fails if the download was tampered with
case $asset in
  *.zip)    unzip -q "$dir/$asset" -d "$dir" ;;
  *.tar.gz) tar -xzf "$dir/$asset" -C "$dir" ;;
esac
sudo install "$dir/$bin" "/usr/local/bin/$bin"
"$bin" --version | head -n1
