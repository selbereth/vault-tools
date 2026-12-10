# Vault tools

Vault end-of-session handoff and weekly vault lint for a Basic Memory vault.

| Skill | What it does |
|---|---|
| `/vault-tools:handoff` | End-of-session update: daily log, project status, questions, todos and decisions. |
| `/vault-tools:check-mail` | Reads new mail in the shared vault, archives and files it, and reports it. |
| `/vault-tools:vault-lint` | Reports layout, frontmatter and rollup problems. Changes nothing. |

They expect a Basic Memory MCP server named `vault` with a project named `memory`.

## Install

```
/plugin marketplace add selbereth/claude-plugins
/plugin install vault-tools@selbereth
```

## Vault contract, checker and hooks

`contract/CONTRACT.md` is the standard a vault follows: layout, agent tags, log line and `todo.md` formats, startup routine and the optional mail module. If a skill or hook disagrees with it, the contract wins. `contract/MIGRATION.md` brings an existing vault under it, additions only. `scaffold/` holds starter files for a fresh vault; `python3 tools/stamp_scaffold.py <out_dir> --owner NAME --project PROJECT --timezone ZONE [--mail --other NAME]` fills them in.

`python3 tools/vault_conform.py <vault_dir> [--mail] [--strict]` checks a local copy or export of a vault against the contract, offline. vault-lint checks the live vault over MCP; the two check different things. Tests: `python3 -m unittest discover -s tools -p "test_*.py"` and `sh hosts/claude-code/tests/test-hooks.sh <scratch dir>`.

The plugin also has hooks: SessionStart prints the clock and the startup reading list, PreToolUse denies daily-log writes that break the contract's log rules, and Stop reminds once to update the vault after file edits. There is also a read-only `vault-reader` subagent. The hooks do nothing until you set the plugin option `vault_project` (`/plugin`, configure vault-tools) to your project name. The skills still use project `memory`, so for now set it to `memory`; making the skills follow the option is a proposed follow-up. On Windows they need Git Bash. Optionally copy `hosts/claude-code/vault-rules.md` to `~/.claude/rules/vault.md` and fill in the project. Setup for claude.ai and other hosts is in `hosts/`.

Updating from 1.3.0: the hooks do nothing until you set `vault_project`, but the skill changes apply as soon as the plugin updates. handoff now writes log lines as `- HH:MM [<agent>] note; open: none` (no work/personal tag in the line; that stays in `tags`) and puts questions in `todo.md` under `# Needs <owner>'s answer` / `## Open` (in a `todo.md` without those headings it uses the heading that is there and does not restructure the file). check-mail marks filed mail `(mail <name>)` without `.md`. Older log lines stay as they are.
