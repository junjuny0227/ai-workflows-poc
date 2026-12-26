# ai-workflows-poc

Sandbox PoC of the themoment-team AI dev pipeline (issue -> PR -> review -> resolve)
running Claude Code on a self-hosted runner with the developer's subscription login.

- `team-guide.md`: team instructions appended to every AI run
- `prompts/`: task prompts
- `.github/workflows/implement.yml`, `resolve.yml`: reusable workflows called by service repos


## Runner on Ubuntu / WSL2

Windows members run everything inside WSL2 (Ubuntu); the sandbox does not work on native Windows.
The runner, the agent CLI and `gh` must all be installed and logged in **inside** WSL2.

```bash
SUDO_ASKPASS="$__hermes_sudo_dir/a" sudo "${__hermes_sudo_o[@]}" apt-get update && SUDO_ASKPASS="$__hermes_sudo_dir/a" sudo "${__hermes_sudo_o[@]}" apt-get install -y git curl jq rsync python3 bubblewrap socat gh
curl -fsSL https://deb.nodesource.com/setup_24.x | SUDO_ASKPASS="$__hermes_sudo_dir/a" sudo "${__hermes_sudo_o[@]}" -E bash - && SUDO_ASKPASS="$__hermes_sudo_dir/a" sudo "${__hermes_sudo_o[@]}" apt-get install -y nodejs
gh auth login                                          # your own GitHub account
SUDO_ASKPASS="$__hermes_sudo_dir/a" sudo "${__hermes_sudo_o[@]}" npm install -g @openai/codex && codex login --device-auth     # Codex, or
curl -fsSL https://claude.ai/install.sh | bash && claude           # Claude Code
```

Then install the Actions runner with your GitHub login as a label, add `AI_AGENT=codex` (or `claude`) to its `.env`,
and start it as a service: `sudo ./svc.sh install $USER && SUDO_ASKPASS="$__hermes_sudo_dir/a" sudo "${__hermes_sudo_o[@]}" ./svc.sh start`.
Check the sandbox with `bash sandbox-check/run.sh`.

Tested on Ubuntu (arm64 VM) with Codex: issue -> PR -> review -> resolve, and restart after reboot.
Not tested yet: the full flow in WSL2, and with Claude Code on Linux.
