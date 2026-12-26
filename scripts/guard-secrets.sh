#!/usr/bin/env bash
# Last check before anything leaves the PC: stops when text looks like it contains a credential.
# Usage: guard-secrets.sh            check the staged diff (added lines) of the current repo
#        guard-secrets.sh <file>     check a file that will be posted to GitHub
set -euo pipefail
re='gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9_-]{20,}|"(access|refresh|id)_token"|eyJ[A-Za-z0-9_-]{15,}\.eyJ'
if [ $# -gt 0 ]; then n=$(grep -cE "$re" "$1" || true)
else n=$(git diff --cached -U0 | grep -E '^\+' | grep -cE "$re" || true); fi
if [ "$n" -gt 0 ]; then
  echo "::error::토큰으로 보이는 문자열이 있어 GitHub로 보내지 않았습니다. (${1:-변경분})"; exit 1
fi
echo "secret guard: clean"
