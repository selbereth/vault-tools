# Vault tools

Vault end-of-session handoff and weekly vault lint for notes on a self-hosted Vault server.

| Skill | What it does |
|---|---|
| `/vault-tools:handoff` | End-of-session update: daily log, project status, questions, todos and decisions. |
| `/vault-tools:check-mail` | Shows the mail questions waiting for your answer (`mail/action-items/`), and acts on your answers. |
| `/vault-tools:vault-lint` | Reports layout, frontmatter and rollup problems. Changes nothing. |

They expect a Vault server connected as an MCP server, normally named `vault` (the claude.ai connector, the `vault` plugin or `claude mcp add`). Its tools are `read`, `list`, `find`, `search`, `write`, `edit`, `move`, `delete`, `backlinks` and `whoami`. The skills find your vault root themselves (the server's root or your user folder). Basic Memory is no longer supported; 2.2.1 is the last release for it.

## Install

```
/plugin marketplace add selbereth/claude-plugins
/plugin install vault-tools@selbereth
```

## Vault contract, checker and hooks

`contract/CONTRACT.md` is the standard a vault follows: layout, agent tags, log line and `todo.md` formats, startup routine with its three tiers (how much a session reads and what it writes) and the optional mail module (an automatic mail agent reads the inbox; other sessions only handle the questions it leaves for you). If a skill or hook disagrees with it, the contract wins. `contract/MIGRATION.md` brings an existing vault under it, additions only. `scaffold/` holds starter files for a fresh vault; `python3 tools/stamp_scaffold.py <out_dir> --owner NAME --timezone ZONE [--mail --other NAME]` fills them in.

`python3 tools/vault_conform.py <vault_dir> [--mail] [--strict]` checks a local copy or export of a vault against the contract, offline. vault-lint checks the live vault over MCP; the two check different things. Tests: `python3 -m unittest discover -s tools -p "test_*.py"` and `sh hosts/claude-code/tests/test-hooks.sh <scratch dir>`.

The plugin also has hooks: SessionStart prints the clock, the tiers and the startup list, and PreToolUse denies daily-log writes that break the contract's log rules. There is also a read-only `vault-reader` subagent. The hooks do nothing until you turn on the plugin option `vault_hooks` (`/plugin`, configure vault-tools). On Windows they need Git Bash. Optionally copy `hosts/claude-code/vault-rules.md` to `~/.claude/rules/vault.md`. Setup for claude.ai and other hosts is in `hosts/`.

Updating from 2.x: the skills and `vault-reader` now call the Vault server's tools. A set `vault_project` option still turns the hooks on; new setups use `vault_hooks`. 3.2.0 removes the Stop reminder for every vault, including one still on contract 1.4.0 or with `- Vault tiers: off`. An existing vault moves to contract 1.5.0 as described in `contract/MIGRATION.md`.
