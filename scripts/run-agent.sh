#!/usr/bin/env bash
# Runs the coding agent chosen on this runner PC (AI_AGENT in the runner's .env; default claude).
# Usage: run-agent.sh <prompt-file> <edit|review>
# Both paths: no GitHub token, project instructions only (no personal global config), team-guide appended.
set -euo pipefail
prompt_file=$1 mode=$2
guide=.ai-workflows/team-guide.md
unset GH_TOKEN GITHUB_TOKEN
echo "agent=${AI_AGENT:-claude} mode=$mode; env tokens visible: $(env | grep -ciE '^(GH|GITHUB)_TOKEN=' || true)"

case "${AI_AGENT:-claude}" in
  claude)
    if [ "$mode" = edit ]; then
      allowed="Read,Edit,Write,Glob,Grep,Bash(npm test),Bash(node --test:*)"
      denied="Bash(gh:*),Bash(git push:*),Bash(curl:*),WebFetch"
    else
      allowed="Read,Glob,Grep,Write,Skill"; denied="Bash,WebFetch"
    fi
    claude -p "$(cat "$prompt_file")" --setting-sources project --append-system-prompt-file "$guide" \
      --allowedTools "$allowed" --disallowedTools "$denied" --max-turns 40
    ;;
  codex)
    # Separate CODEX_HOME keeps the personal ~/.codex/AGENTS.md, config.toml, MCP servers and plugins out;
    # only the login is shared. --disable apps removes ChatGPT connectors (one of them is GitHub).
    # workspace-write sandbox: writes limited to the checkout, network off.
    export CODEX_HOME="$HOME/.codex-ci"
    mkdir -p "$CODEX_HOME"; ln -sf "$HOME/.codex/auth.json" "$CODEX_HOME/auth.json"
    codex exec --ephemeral --ignore-rules --disable apps -s workspace-write \
      -c developer_instructions="$(cat "$guide")" "$(cat "$prompt_file")"
    ;;
  *) echo "::error::unknown AI_AGENT '${AI_AGENT}' (claude|codex)"; exit 1 ;;
esac
