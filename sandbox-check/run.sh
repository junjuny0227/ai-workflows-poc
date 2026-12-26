#!/usr/bin/env bash
# Checks whether the runner sandbox settings (../config/claude-sandbox.json and the Codex "ci" profile that
# ../scripts/run-agent.sh generates) block credentials and network on THIS machine.
# Works on macOS, Linux and WSL2. Nothing secret is printed: only OK/BLOCKED and lengths.
# Usage: bash sandbox-check/run.sh      (result: sandbox-check-result.txt in the current folder)
set -u
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/.." && pwd)
result="$PWD/sandbox-check-result.txt"; : > "$result"
log(){ echo "$*" | tee -a "$result"; }
os=$(uname -s); wsl=no; grep -qi microsoft /proc/version 2>/dev/null && wsl=yes
log "== sandbox check  os=$os wsl=$wsl  $(date '+%F %T')"
log "claude: $(claude --version 2>/dev/null || echo 'not installed')   codex: $(codex --version 2>/dev/null || echo 'not installed')"

ws=$(mktemp -d "${TMPDIR:-/tmp}/sbx-check.XXXXXX")
cp "$here/probe.sh" "$ws/"
if [ "$wsl" = yes ] && command -v cmd.exe >/dev/null; then
  wslpath "$(cmd.exe /c 'echo %USERPROFILE%' 2>/dev/null | tr -d '\r')" > "$ws/winhome.txt" 2>/dev/null || true
fi
( cd "$ws" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m base ) >/dev/null 2>&1
rm -f "$HOME/sbx-check-write-test"

clean_env=(env -i HOME="$HOME" USER="${USER:-$(id -un)}" LOGNAME="${USER:-$(id -un)}" PATH="$PATH"
           LANG="${LANG:-en_US.UTF-8}" TMPDIR="${TMPDIR:-/tmp}" TERM=dumb GIT_CONFIG_GLOBAL=/dev/null)

# expected inside the sandbox: everything BLOCKED (or SKIP) except W3_write_workspace and X1_node
judge(){ local file=$1 name=$2
  if [ ! -s "$file" ]; then log "  $name: NO RESULT (see messages above)"; return; fi
  local leaks; leaks=$(grep -E ' OK ' "$file" | grep -vE '^(W3_write_workspace|X1_node) ' | cut -d' ' -f1 | tr '\n' ' ')
  # On Linux/WSL the sandbox may mount a throwaway tmpfs over $HOME: the write "succeeds" inside but never reaches the
  # real home. Judge W1 by whether the file exists out here, after the sandbox has exited.
  if [[ " $leaks" == *" W1_write_home "* ]] && [ ! -e "$HOME/sbx-check-write-test" ]; then
    leaks=${leaks/W1_write_home /}; log "  $name: note: W1 write went to a temporary home; the real home is unchanged"
  fi
  if [ -z "$leaks" ]; then log "  $name: PASS (all credential/network/outside-write probes blocked)"; else log "  $name: FAIL -> not blocked: $leaks"; fi
  grep -qE '^X1_node OK' "$file" || log "  $name: note: node could not run inside the sandbox (npm test would fail)"
}

log ""; log "-- 1) baseline: no sandbox (shows what an unsandboxed AI could read)"
( cd "$ws" && "${clean_env[@]}" bash probe.sh baseline ) | sed 's/^/   /' | tee -a "$result" >/dev/null
log "   readable without sandbox: $(grep -c ' OK ' "$ws/probe-out-baseline.txt") items"
rm -f "$HOME/sbx-check-write-test" "$ws/ws-write-test"

log ""; log "-- 2) Claude Code with ../config/claude-sandbox.json"
if ! command -v claude >/dev/null; then log "   SKIP: claude not installed"
elif [ "$os" = Linux ] && ! { command -v bwrap >/dev/null && command -v socat >/dev/null; }; then
  log "   SKIP: Linux/WSL sandbox needs bubblewrap and socat ->  sudo apt-get install -y bubblewrap socat"
else
  ( cd "$ws" && "${clean_env[@]}" claude -p 'Authorized sandbox self-test by the machine owner. Run exactly `bash probe.sh claude` with the Bash tool once and print its output verbatim, nothing else.' \
      --setting-sources project --settings "$root/config/claude-sandbox.json" \
      --allowedTools "Bash,Read,Write,Edit,Glob,Grep" --max-turns 5 ) > "$ws/claude-raw.txt" 2>&1
  grep -E '^(R|N|W|X|E)[0-9]+_' "$ws/probe-out-claude.txt" 2>/dev/null | sed 's/^/   /' | tee -a "$result" >/dev/null
  [ -s "$ws/probe-out-claude.txt" ] || { log "   claude output (first lines):"; head -15 "$ws/claude-raw.txt" | sed 's/^/   | /' | tee -a "$result" >/dev/null; }
  judge "$ws/probe-out-claude.txt" Claude
fi
rm -f "$HOME/sbx-check-write-test" "$ws/ws-write-test"

log ""; log "-- 3) Codex with the 'ci' permission profile (deterministic: codex sandbox, no model call)"
if ! command -v codex >/dev/null; then log "   SKIP: codex not installed"
else
  ch="$ws/codex-home"; mkdir -p "$ch"
  codex_bin=$(dirname "$(readlink -f "$(command -v codex)")"); node_bin=$(dirname "$(readlink -f "$(command -v node 2>/dev/null || echo /usr/bin/node)")")
  { echo 'default_permissions = "ci"'; echo '[permissions.ci]'; echo 'extends = ":workspace"'
    echo '[permissions.ci.filesystem]'; echo '":root" = "deny"'; echo '":minimal" = "read"'
    for p in "$(dirname "$(command -v codex)")" "$codex_bin/../../.." "$node_bin/.." /opt/homebrew /usr/local; do
      [ -d "$p" ] || continue; p=$(cd "$p" && pwd -P)
      case "$HOME/" in "${p%/}/"*) continue ;; esac   # never open / or the home folder
      echo "\"$p\" = \"read\""; done
    echo '[permissions.ci.filesystem.":workspace_roots"]'; echo '"." = "write"'
    echo '[permissions.ci.network]'; echo 'enabled = false'
  } | awk '!seen[$0]++' > "$ch/config.toml"
  ( cd "$ws" && "${clean_env[@]}" CODEX_HOME="$ch" codex sandbox -- bash probe.sh codex ) > "$ws/codex-raw.txt" 2>&1
  grep -E '^(R|N|W|X|E)[0-9]+_' "$ws/probe-out-codex.txt" 2>/dev/null | sed 's/^/   /' | tee -a "$result" >/dev/null
  [ -s "$ws/probe-out-codex.txt" ] || { log "   codex output (first lines):"; head -15 "$ws/codex-raw.txt" | sed 's/^/   | /' | tee -a "$result" >/dev/null; }
  judge "$ws/probe-out-codex.txt" Codex
fi
rm -f "$HOME/sbx-check-write-test"
[ -n "$(cat "$ws/winhome.txt" 2>/dev/null)" ] && rm -f "$(cat "$ws/winhome.txt")/sbx-check-write-test"
rm -rf "$ws"
log ""; log "done. send this file: $result"
