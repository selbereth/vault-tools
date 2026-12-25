# Vault (shared memory)

This is a pointer, not the rules. You share a vault with the owner and their other AI agents: a Vault server, connected as the MCP server `vault`. Its tools are `read`, `list`, `find`, `search`, `write`, `edit`, `move`, `delete`, `backlinks` and `whoami` under the server's prefix (for example `mcp__claude_ai_vault__read`); if they are deferred, load them with ToolSearch.

- The vault root is the server's root if `README.md` is there, otherwise your user folder (`whoami` gives the user). No tool needs a `project` argument.
- Your agent tag is `claude-code`. If `info/agents.md` has no row for it, add your row before your first log line (CONTRACT.md section 2).
- The rules are in `CONTRACT.md` at the vault root. If anything here or in a hook message disagrees with it, CONTRACT.md wins.
- The startup routine and its tiers (how much to read, when to write) are CONTRACT.md section 4; the vault-tools SessionStart hook prints them.
- A subagent runs no startup and writes no log line unless its task says so.
- If the vault cannot be reached, say so. Never guess what is in it.
