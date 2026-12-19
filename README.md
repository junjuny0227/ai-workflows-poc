# ai-workflows-poc

Sandbox PoC of the themoment-team AI dev pipeline (issue -> PR -> review -> resolve)
running Claude Code on a self-hosted runner with the developer's subscription login.

- `team-guide.md`: team instructions appended to every AI run
- `prompts/`: task prompts
- `.github/workflows/implement.yml`, `resolve.yml`: reusable workflows called by service repos
