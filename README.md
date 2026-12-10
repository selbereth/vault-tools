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
