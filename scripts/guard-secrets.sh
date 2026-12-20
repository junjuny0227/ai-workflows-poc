#!/usr/bin/env bash
# Blocks a push when the staged diff looks like it contains a credential
# (the agent can read its own login files, so this is the last check before anything leaves the PC).
set -euo pipefail
if git diff --cached -U0 | grep -E '^\+' | grep -qE 'gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9_-]{20,}|"(access|refresh|id)_token"|eyJ[A-Za-z0-9_-]{15,}\.eyJ'; then
  echo "::error::변경분에 토큰으로 보이는 문자열이 있어 push를 막았습니다."; exit 1
fi
echo "secret guard: clean"
