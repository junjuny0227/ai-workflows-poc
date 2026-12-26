#!/usr/bin/env bash
# Runs the coding agent chosen on this runner PC (AI_AGENT in the runner's .env; default claude).
# Usage: run-agent.sh <workdir> <prompt-file> <edit|review>
#
# Security model (see docs in README): the AI runs inside an OS sandbox
#   - reads outside <workdir> are blocked (gh/codex/claude logins, keychain, runner credentials, ~/Documents)
#   - no network for the commands it runs; writes only inside <workdir>, never to .git/.github/.claude
#   - a minimal environment (env -i): no tokens or personal variables reach it
# Nothing the AI writes is executed outside the sandbox: the script step copies files out and pushes from a clean checkout.
set -euo pipefail
workdir=$(cd "$1" && pwd) prompt_file=$(cd "$(dirname "$2")" && pwd)/$(basename "$2") mode=$3
wf=$(cd "$(dirname "$0")/.." && pwd)
guide="$wf/team-guide.md"
clean_env=(env -i HOME="$HOME" USER="${USER:-$(id -un)}" LOGNAME="${USER:-$(id -un)}" PATH="$PATH"
           LANG="${LANG:-en_US.UTF-8}" TMPDIR="${TMPDIR:-/tmp}" TERM=dumb
           GIT_CONFIG_GLOBAL=/dev/null npm_config_cache="$workdir/.ai-cache/npm" npm_config_update_notifier=false)
echo "agent=${AI_AGENT:-claude} mode=$mode workdir=$workdir; env vars passed: $("${clean_env[@]}" env | cut -d= -f1 | tr '\n' ' ')"
cd "$workdir"

case "${AI_AGENT:-claude}" in
  claude)
    if [ "$mode" = edit ]; then
      allowed="Bash,Read,Edit,Write,Glob,Grep"; denied="WebFetch,WebSearch"     # Bash is safe only because it is sandboxed
    else
      allowed="Read,Glob,Grep,Write,Skill"; denied="Bash,WebFetch,WebSearch"
    fi
    "${clean_env[@]}" claude -p "$(cat "$prompt_file")" --setting-sources project \
      --settings "$wf/config/claude-sandbox.json" --append-system-prompt-file "$guide" \
      --allowedTools "$allowed" --disallowedTools "$denied" --max-turns 40
    ;;
  codex)
    # Separate CODEX_HOME: personal AGENTS.md, config, MCP servers and plugins stay out; only the login is shared.
    # Permission profile "ci": deny reading the whole disk except runtime paths and the workspace; network off.
    # (Do not pass -s/--sandbox: it replaces the permission profile.)
    export CODEX_HOME="$HOME/.codex-ci"
    mkdir -p "$CODEX_HOME"; ln -sf "$HOME/.codex/auth.json" "$CODEX_HOME/auth.json"
    codex_bin=$(dirname "$(readlink -f "$(command -v codex)")")
    node_bin=$(dirname "$(readlink -f "$(command -v node)")")
    { echo 'default_permissions = "ci"'
      echo '[permissions.ci]'; echo 'extends = ":workspace"'
      echo '[permissions.ci.filesystem]'
      echo '":root" = "deny"'; echo '":minimal" = "read"'
      # codex and node binaries, including every directory on their symlink chains (e.g. packages/standalone/current -> releases/x)
      for p in "$(dirname "$(command -v codex)")" "$codex_bin/../../.." "$(dirname "$(command -v node)")" "$node_bin/.." /opt/homebrew /usr/local; do
        [ -d "$p" ] || continue
        p=$(cd "$p" && pwd -P)
        # with /usr/bin/node or /usr/local/bin/codex the "../.." above would open the whole disk or the home folder
        case "$HOME/" in "${p%/}/"*) continue ;; esac
        echo "\"$p\" = \"read\""
      done
      echo '[permissions.ci.filesystem.":workspace_roots"]'
      echo '"." = "write"'; echo '".github" = "read"'; echo '".claude" = "read"'
      echo '[permissions.ci.network]'; echo 'enabled = false'
    } | awk '!seen[$0]++' > "$CODEX_HOME/config.toml"
    # review uses the same profile: ":read-only" would allow reading the whole disk, and work/ is thrown away anyway
    "${clean_env[@]}" CODEX_HOME="$CODEX_HOME" codex exec --ephemeral --ignore-rules --disable apps \
      -c developer_instructions="$(cat "$guide")" "$(cat "$prompt_file")" </dev/null
    ;;
  *) echo "::error::unknown AI_AGENT '${AI_AGENT}' (claude|codex)"; exit 1 ;;
esac
