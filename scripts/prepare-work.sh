#!/usr/bin/env bash
# Makes <work>, the only folder the AI sees, from the trusted <clean> checkout.
# Usage: prepare-work.sh <clean> <work> [<base-ref> <restore|refuse>]
#
# With a base ref (PR jobs) the checkout holds someone's PR, and its agent settings (.claude hooks, .mcp.json ...)
# would run outside the sandbox on this PC. So protected files the PR changed are
#   restore: put back to the base version in <work> (review: the PR is only read, nothing is copied back)
#   refuse:  a reason to stop (resolve: a person has to handle such a PR)
set -euo pipefail
clean=$1 work=$2 base=${3:-} mode=${4:-}
# shellcheck source=scripts/protected-paths.sh
. "$(dirname "$0")/protected-paths.sh"
rsync -a --exclude=.git "$clean/" "$work/"
# a PR could carry these folders (or symlinks with these names) in its own tree
rm -rf "$work/.ai-in" "$work/.ai-out" "$work/.ai-cache"

if [ -n "$base" ]; then
  mb=$(git -C "$clean" merge-base "$base" HEAD)
  changed=$(git -C "$clean" -c core.quotePath=false diff --no-renames --name-only "$mb" HEAD | grep -E "$PROTECTED_RE" || true)
  if [ -n "$changed" ]; then
    if [ "$mode" != restore ]; then
      echo "::error::이 PR은 보호 경로를 바꾸고 있어 AI가 처리하지 않습니다. 사람이 확인해 주세요:"; echo "$changed"; exit 1
    fi
    while IFS= read -r f; do
      rm -rf "${work:?}/$f"
      if git -C "$clean" cat-file -e "$mb:$f" 2>/dev/null; then
        mkdir -p "$(dirname "$work/$f")"; git -C "$clean" show "$mb:$f" > "$work/$f"
      fi
      echo "restored to base for the AI: $f"
    done <<<"$changed"
  fi
fi

# a fresh local git repo (made outside the sandbox) so the AI can use git diff and the agent finds its project root here;
# the sandbox keeps .git read-only and apply-ai-changes never copies it back
git -C "$work" init -q
git -C "$work" -c core.hooksPath=/dev/null add -A
git -C "$work" -c core.hooksPath=/dev/null -c user.name=base -c user.email=base@local commit -qm base
mkdir -p "$work/.ai-in" "$work/.ai-out"
