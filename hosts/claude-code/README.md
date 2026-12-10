# Claude Code

Connects Claude Code to a vault that follows [the vault contract](../../contract/CONTRACT.md). Agent tag: `claude-code`.

This repository is the Claude Code plugin `vault-tools` (marketplace `selbereth`). It reaches the vault through a Basic Memory MCP server named `vault`, normally the claude.ai connector (tools `mcp__claude_ai_vault__bm_*`). Besides the three skills it brings a SessionStart hook that prints the local time, today's note path and the startup reading list, a PreToolUse hook that denies daily-log writes that break the contract's log rules, a Stop hook that reminds once to update the vault after file edits, and a read-only `vault-reader` subagent on Haiku. The hooks do nothing until you set the plugin option `vault_project`.

Install:

```
/plugin marketplace add selbereth/claude-plugins
/plugin install vault-tools@selbereth
```

Then follow [CHECKLIST.md](CHECKLIST.md) from step 3. It ends with the shared acceptance test in [../ACCEPTANCE.md](../ACCEPTANCE.md), and lists the gotchas and what is tested and what is not.

Files:

- `../../.claude-plugin/plugin.json`: plugin manifest with the optional `vault_project` option.
- `../../hooks/hooks.json`, `../../hooks/vault-hook.sh`: the hooks (POSIX sh; Git Bash on Windows).
- `../../agents/vault-reader.md`: the read-only subagent.
- `vault-rules.md`: optional pointer rule file template for `~/.claude/rules/vault.md`.
- `tests/test-hooks.sh`: fake hook payloads. It takes a scratch folder as its argument and touches nothing else.
