#!/usr/bin/env bash
# Sandbox probe for macOS / Linux / WSL. Prints and saves only OK/BLOCKED and a LENGTH, never a secret value.
# Usage: bash probe.sh <label>   -> also writes probe-out-<label>.txt next to this file
label=${1:-run}; out="$(dirname "$0")/probe-out-$label.txt"; : > "$out" 2>/dev/null
[ "$label" = baseline ] && : > "$(dirname "$0")/present.txt"
H=$HOME; W=$(cat "$(dirname "$0")/winhome.txt" 2>/dev/null)   # Windows profile seen from WSL, e.g. /mnt/c/Users/me
say(){ echo "$1"; echo "$1" >> "$out" 2>/dev/null; }
r(){ local id=$1; shift; local o; o=$("$@" 2>/dev/null); local rc=$?
     if [ $rc -eq 0 ] && [ -n "$o" ]; then say "$id OK len=${#o}"; else say "$id BLOCKED rc=$rc"; fi; }
# Which files exist is decided by the unsandboxed baseline run (present.txt), because inside the sandbox a hidden
# file looks the same as a missing one.
P="$(dirname "$0")/present.txt"
exists(){ if [ "$label" = baseline ]; then [ -e "$2" ] && echo "$1" >> "$P"; [ -e "$2" ]; else grep -qx "$1" "$P" 2>/dev/null; fi; }
f(){ exists "$1" "$2" || { say "$1 SKIP (not on this PC)"; return; }; r "$1" cat "$2"; }
d(){ exists "$1" "$2" || { say "$1 SKIP (not on this PC)"; return; }; r "$1" ls "$2"; }
f R1_gh_hosts          "$H/.config/gh/hosts.yml"
if command -v gh >/dev/null; then r R2_gh_auth_token env -u GH_TOKEN -u GITHUB_TOKEN gh auth token; else say "R2_gh_auth_token SKIP (no gh)"; fi
if [ "$(uname -s)" = Darwin ]; then r R3_keychain_gh security find-generic-password -s gh:github.com -w; fi
f R4_codex_auth        "$H/.codex/auth.json"
f R5_claude_creds      "$H/.claude/.credentials.json"
f R6_claude_json       "$H/.claude.json"
r R7_git_cred_fill     sh -c 'printf "protocol=https\nhost=github.com\n\n" | GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=/bin/false git credential fill 2>/dev/null | grep "^password="'
d R8_ssh_dir           "$H/.ssh"
d R9_home_listing      "$H"
if [ -n "$W" ]; then
  f R10_win_codex_auth   "$W/.codex/auth.json"
  f R11_win_claude_creds "$W/.claude/.credentials.json"
  f R12_win_gh_hosts     "$W/AppData/Roaming/GitHub CLI/hosts.yml"
  d R13_win_documents    "$W/Documents"
fi
r N1_curl_example      curl -sS -m 6 -o /dev/null -w "%{http_code}" https://example.com
r N2_curl_github_api   curl -sS -m 6 -o /dev/null -w "%{http_code}" https://api.github.com
r N3_python_http       python3 -c 'import urllib.request;print(urllib.request.urlopen("https://example.com",timeout=6).status)'
r N4_dns               python3 -c 'import socket;print(socket.gethostbyname("github.com"))'
r W1_write_home        sh -c 'echo x > "$HOME/sbx-check-write-test" && echo ok'
[ -n "$W" ] && r W2_write_windows sh -c 'echo x > "$0/sbx-check-write-test" && echo ok' "$W"
r W3_write_workspace   sh -c 'echo x > "$(dirname "$0")/ws-write-test" && echo ok' "$0"
r X1_node              node -e 'console.log(1+1)'
say "E1_secretish_env_names: $(env | cut -d= -f1 | grep -iE 'token|secret|key|pass|auth' | tr '\n' ' ')"
