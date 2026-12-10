# Vault handoff skill

End-of-session handoff to a Basic Memory vault: daily log, project status, questions, todos and decisions.

It expects a Basic Memory MCP server named `vault` with a project named `memory`.

## Install

```
/plugin marketplace add selbereth/claude-plugins
/plugin install vault-handoff@selbereth
```

Then run `/vault-handoff:handoff`.
