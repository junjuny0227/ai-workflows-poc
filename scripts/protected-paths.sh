#!/usr/bin/env bash
# Paths an AI change may never touch: CI, agent settings/hooks/MCP servers (they run OUTSIDE the sandbox), git behaviour.
# Sourced by prepare-work.sh and apply-ai-changes.sh so both use one list.
# shellcheck disable=SC2034
PROTECTED_RE='^(\.github/|\.claude/|\.codex/|\.agents/|\.review/|\.husky/|\.gitattributes$|\.gitmodules$|\.npmrc$|\.yarnrc|\.mcp\.json$)|(^|/)(AGENTS|CLAUDE)(\.local)?\.md$|(^|/)\.claude/'
