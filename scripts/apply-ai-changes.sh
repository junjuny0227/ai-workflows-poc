#!/usr/bin/env bash
# Copies the AI's result from <workdir> into the trusted <clean> checkout and stages it.
# Runs OUTSIDE the sandbox, so it never executes anything from <workdir>: no hooks, no tests, no installs.
# Usage: apply-ai-changes.sh <workdir> <clean>
set -euo pipefail
work=$1 clean=$2
# shellcheck source=scripts/protected-paths.sh
. "$(dirname "$0")/protected-paths.sh"
rsync -a --delete --no-specials --no-devices \
  --exclude=.git --exclude=.ai-in --exclude=.ai-out --exclude=.ai-cache --exclude=node_modules "$work/" "$clean/"
cd "$clean"
git -c core.hooksPath=/dev/null add -A
fail=0
# 1) paths an AI change may never touch: CI, agent settings/hooks, git behaviour
bad=$(git -c core.quotePath=false diff --cached --no-renames --name-only | grep -E "$PROTECTED_RE" || true)
[ -n "$bad" ] && { echo "::error::AI changed protected paths:"; echo "$bad"; fail=1; }
# 2) no symlinks (could point at ~/.ssh, ~/.codex/auth.json ...)
links=$(git diff --cached --raw | awk '$2=="120000"{print $NF}' || true)
[ -n "$links" ] && { echo "::error::AI added symlinks:"; echo "$links"; fail=1; }
# 3) no new install/lifecycle scripts in package.json
if git diff --cached --name-only | grep -qE '(^|/)package\.json$'; then
  if git diff --cached -U0 -- '*package.json' | grep -E '^\+.*"(pre|post)?(install|prepare|prepublish|prepack)"' ; then
    echo "::error::AI added npm lifecycle scripts"; fail=1
  fi
fi
exit $fail
