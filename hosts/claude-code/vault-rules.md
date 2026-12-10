# Vault (shared memory)

This is a pointer, not the rules. You share a vault with the owner and their other AI agents: a Basic Memory MCP server called `vault`. Its tools are `mcp__claude_ai_vault__bm_*` (or `mcp__vault__bm_*` if it was added with `claude mcp add`); if they are deferred, load them with ToolSearch.

- Pass `project: "{{PROJECT}}"` on every bm_* call.
- Your agent tag is `claude-code`. If `info/agents.md` has no row for it, add your row before your first log line (CONTRACT.md section 2).
- The rules are in `CONTRACT.md` at the vault root. If anything here or in a hook message disagrees with it, CONTRACT.md wins.
- The startup routine is CONTRACT.md section 4; the vault-tools SessionStart hook prints the reading list.
- If the vault cannot be reached, say so. Never guess what is in it.
