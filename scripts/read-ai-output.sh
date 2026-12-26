#!/usr/bin/env bash
# Prints one file the AI wrote to <work>/.ai-out, for a script step that will post it to GitHub.
# This runs OUTSIDE the sandbox, so a link would let the AI publish files it cannot read itself
# (.ai-out/summary.md -> ~/.codex/auth.json). Only plain files are accepted, and text that looks like a credential is refused.
# Usage: read-ai-output.sh <work> <name>     exit 3 = the file does not exist
set -euo pipefail
name=$2 dir="$1/.ai-out" f="$1/.ai-out/$2"
die(){ echo "::error::AI 출력 $name: $1" >&2; exit 1; }
[ -L "$dir" ] && die ".ai-out이 링크입니다"
[ -L "$f" ] && die "링크는 허용하지 않습니다"
[ -e "$f" ] || exit 3
[ -f "$f" ] || die "일반 파일이 아닙니다"
[ -n "$(find "$f" -prune -links 1)" ] || die "하드링크는 허용하지 않습니다"
[ "$(wc -c < "$f")" -le 200000 ] || die "너무 큽니다"
bash "$(dirname "$0")/guard-secrets.sh" "$f" >&2
cat "$f"
