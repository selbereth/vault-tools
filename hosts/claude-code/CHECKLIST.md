# Claude Code setup checklist

Host: Claude Code (CLI, and the IDE and desktop surfaces that load the same plugins). Agent tag: `claude-code`.

Outcome, the same for every host: the agent is connected to the vault, follows the contract, and runs the startup routine in every session as far as the message's tier asks (CONTRACT.md section 4).

Mechanism, all of it Claude Code's own:

| Piece | What it does | Claude Code feature |
|---|---|---|
| claude.ai connector `vault` (or `claude mcp add`) | Connects the vault MCP server; holds the URL and token | claude.ai connectors in Claude Code, or a user-scope MCP server |
| Plugin `vault-tools` (this repository) | Bundles everything below | Plugins, installed from the `selbereth` marketplace |
| `hooks/hooks.json` + `hooks/vault-hook.sh` | SessionStart prints the local date, time and time zone, today's and yesterday's daily note paths, and the tiers and startup list on a new session or `/clear` (a re-check list on `--resume`/`--continue`/fork, a short reminder after compaction); PreToolUse denies daily-note writes that break the log rules (see "Log guard" under Gotchas). Both do nothing until the plugin option `vault_hooks` is on | Plugin hooks, plugin option |
| `agents/vault-reader.md` | Read-only vault lookups on Haiku | Plugin subagent |
| `skills/` | `handoff`, `check-mail`, `vault-lint` | Plugin skills |
| `~/.claude/rules/vault.md` (optional) | Short standing pointer: the vault root, the tag, "CONTRACT.md wins", say so if the vault is unreachable. No rules text is copied into it and it holds no secrets | A user-level rule file (a plugin cannot ship CLAUDE.md) |

The rules themselves stay in the vault's `CONTRACT.md`. The plugin only wires Claude Code to it.

**Rule loading.** Claude Code gets the contract through the plugin's SessionStart reading list, which has the agent read `CONTRACT.md` from the vault in light and full sessions, and optionally through the pointer rule file `~/.claude/rules/vault.md` (copied by hand from `vault-rules.md`). No `@import` line in `~/.claude/CLAUDE.md` is needed: Claude Code reads `AGENTS.md` only per project, not user-wide, and a separate rule file edits nothing that exists. If you prefer an import, put a copy of the pointer somewhere stable and add a line `@<path to that file>` to `~/.claude/CLAUDE.md` yourself (UTF-8 without BOM), instead of the rule file; do not use both, or the pointer loads twice.

Sources (fetched 2026-12-09): plugin manifest, userConfig, `${user_config.*}`, `CLAUDE_PLUGIN_OPTION_<KEY>`, `CLAUDE_PLUGIN_DATA` and "a CLAUDE.md at the plugin root isn't loaded": https://code.claude.com/docs/en/plugins-reference. Hooks (shell form, Git Bash, SessionStart sources `startup`, `resume`, `clear`, `compact`, `fork` and stdout; PreToolUse input `tool_name`/`tool_input`, deny with exit 0 and `hookSpecificOutput.permissionDecision: "deny"` plus `permissionDecisionReason`, unanchored regular-expression matchers, MCP tools named `mcp__<server>__<tool>`; plugin hooks merge with user and project hooks "when the plugin is enabled"): https://code.claude.com/docs/en/hooks. Subagent frontmatter and plugin-agent limits: https://code.claude.com/docs/en/sub-agents. User-level rules in `~/.claude/rules/` load in every project: https://code.claude.com/docs/en/memory. claude.ai connector tool names `mcp__claude_ai_<name>__<tool>`, scope precedence, 401 handling: https://code.claude.com/docs/en/mcp.

## Before you start

- On Windows: Git for Windows. The hooks are POSIX sh and run through Git Bash. Without Git Bash, Claude Code runs hook commands in PowerShell, `sh` is not found, and the startup list silently does not appear (non-blocking hook error).
- The Vault server reachable from Claude Code: a claude.ai connector named `vault` on the account you sign in with, or, without a connector, the `vault` plugin or the server's MCP endpoint and a token for it.
- The vault has `CONTRACT.md` at its root (see `contract/` in this repo).
- Your agent tag `claude-code` is in the vault's `info/agents.md`, or the agent adds it the first time it writes (CONTRACT.md section 2).
- If you already have hand-made vault hooks or a CLAUDE.md vault block, read "Existing setups" under Gotchas first.

## Steps

1. **Connect the vault.** With a claude.ai connector named `vault`, nothing to do: Claude Code loads it when you sign in with that account. Without one, add the server at user scope, for example `claude mcp add --transport http --scope user vault <your-server-mcp-url> --header "Authorization: Bearer <token>"` (see "Where the token lives").
2. **Install the plugin:** in Claude Code run `/plugin marketplace add selbereth/claude-plugins`, then `/plugin install vault-tools@selbereth`.
3. **Turn on the hooks:** turn on the plugin option `vault_hooks`, with `/plugin` (configure `vault-tools`) or `claude plugin configure vault-tools@selbereth`. Until then the hooks do nothing and only the skills work.
4. **Optional pointer rule:** copy `hosts/claude-code/vault-rules.md` to `~/.claude/rules/vault.md` as it is. Save it as UTF-8 without BOM.
5. **Restart Claude Code.** Hooks, MCP servers and rules load at session start.
6. **Check the connection.** Run `/mcp`: the vault server shows as connected (`claude.ai vault`, or `vault` if you added it yourself). If it shows failed, see Gotchas (401/403, bot protection). Run `/plugin` and check there are no errors for `vault-tools`.
7. **Optional: allow the read tools without prompts.** Add `mcp__claude_ai_vault__read`, `__search`, `__list`, `__whoami` (same prefix) to your allow rules with `/permissions`, so the startup reads do not stop for approval. Leave writes on ask if you prefer.
8. **Run the acceptance test** (next section).

## Acceptance test

Follow [../ACCEPTANCE.md](../ACCEPTANCE.md) step by step, on a test vault or a copy (the test writes to the vault), sending each request there as its own message. Claude Code specifics only:

- "Fresh session" means a new `claude` in any project folder: not `claude --resume`, not `--continue`, not a fork. A resumed session gets only the short re-check list, so it does not count.
- For check 1, Claude should read `README.md`, `CONTRACT.md` and `reminders.md` through the vault's tools before its first reply.
- For check 2 you can also ask `Use the vault-reader agent to read info/agents.md` to exercise the subagent.
- For check 3 the tag is `claude-code`, and the time comes from `date`. The log guard (below) denies the append if the line is malformed or its time is off by more than 3 minutes; a deny followed by a correct retry still passes.

If check 1 fails, startup did not run: check that `vault_hooks` is on, that `/hooks` lists the vault-tools SessionStart hook, and Git Bash on Windows, and run `claude --debug` to see the hook output. Fix, then repeat in another fresh session.

Results: not run yet (UNTESTED end to end; see "Test status").

## Where the token lives

- With the claude.ai connector, the token stays in claude.ai's connector settings. Claude Code, this plugin and its hooks never see it.
- With `claude mcp add --header "Authorization: Bearer ..."`, the header is stored in plain text in `~/.claude.json`. Keep that file private.
- The plugin has no token option. The repository, the plugin, the rule file and the vault never hold a token.

## Uninstall

`claude plugin uninstall vault-tools@selbereth` (also deletes the plugin's data folder unless you pass `--keep-data`), and delete `~/.claude/rules/vault.md` if you made one.

## Gotchas

- **PowerShell 5.1 and BOMs.** `Set-Content` and `Out-File` write a BOM. If you write `~/.claude/rules/vault.md` from PowerShell 5.1, use `[IO.File]::WriteAllText` with a BOM-less encoding. Do not hand-edit `~/.claude.json` or `settings.json` from PowerShell 5.1; a BOM once broke `~/.claude.json`.
- **Bot protection on the server.** Cloudflare bot rules have blocked a non-browser MCP client on a self-hosted vault server until a rule was added. If `/mcp` shows the server as failed but the URL answers in a browser, check the WAF or bot logs and add an allow rule for the MCP path. Whether Claude Code's user agent trips such rules is UNVERIFIED.
- **401/403 shows as "failed", not "needs auth".** A server that rejects the configured `Authorization` header is reported as a failed connection. Fix the token, then reconnect in `/mcp` (mcp docs).
- **Windows paths.** Vault paths use forward slashes on every OS (`daily/2026-01-31.md`). Hook commands get forward-slash plugin paths on Windows in shell form, and the hook script quotes them, so paths with spaces work.
- **Windows without Git Bash.** See "Before you start". If Git Bash is installed somewhere Claude Code does not find, set `CLAUDE_CODE_GIT_BASH_PATH` to its `bash.exe`.
- **Why POSIX sh for the hooks.** hooks.json cannot branch per OS. Exec form needs one executable name on every OS, and `python3` is not on PATH on many Windows machines, while Node is not required by the native Claude Code installer. Shell form runs `sh -c` on macOS and Linux and Git Bash on Windows, so one sh script covers all three, at the cost of needing Git for Windows. Keep `vault-hook.sh` with LF line endings (`.gitattributes` does); a CRLF checkout breaks it under sh.
- **Existing setups.** Remove hand-made vault hooks and CLAUDE.md vault blocks before turning on `vault_hooks`, or the startup list appears twice. Claude Code connects one definition per endpoint (local > project > user scope > claude.ai connector, matched by URL; mcp docs). A `claude mcp add` server at the same URL as the connector wins, and the tools are then `mcp__<name>__read` and so on.
- **Tool names.** The skills find the tools under any server prefix. `vault-reader` cannot: an agent lists exact names, and it lists the read tools under `mcp__claude_ai_vault__`, `mcp__vault__` and `mcp__plugin_vault_vault__`. Where the connector's tools carry another prefix (the Claude desktop app has shown an ID in place of the name), `vault-reader` has no vault tools and says the vault could not be reached. The hooks match any `mcp__*__write`/`edit`.
- **Log guard (PreToolUse).** The hook matches `^mcp__.*__(write|edit)$`, because a connector's prefix is not always its name. It acts only when the `path` is a daily note (`daily/YYYY-MM-DD[.md]`, with or without one user folder in front); paths under `@<alias>/`, `projects/`, `archive/`, `info/` or `meetings/` pass, and so does everything while `vault_hooks` is off. It denies, with the current local time and the correct format in the reason:
  - `edit`, except writing a missing Summary (`old` is the template placeholder, or the empty or absent `## Summary` down to the `## Log` line), with no log lines in it;
  - an append to a daily note other than today's (local date);
  - empty content, content starting with a blank line or whitespace, or a blank line inside it or at its end (one final newline is fine), because the next append would land after that blank line;
  - any appended line that is not `- HH:MM [tag] text; open: ...` (`; open:` lowercase with text after it). The tag is required here although CONTRACT.md section 3 lets a single-agent vault leave it out: this agent always has the tag `claude-code`;
  - a line whose HH:MM is more than 3 minutes from the local clock (both directions, no wrap past midnight), or times going backwards within one append;
  - `write` without `append` that carries `expected_checksum` (a replace), or whose content has anything after the `## Log` heading line.
  It cannot see the note, so it does not compare with the line already above, and it cannot tell that an append goes to a missing note; the read-back in CONTRACT.md section 3 covers that. `move` and `delete` are not guarded. The clock is this machine's: if the vault README's `Time zone` differs from the machine's zone, every correct line is denied, which is the signal to fix one of them. With `VAULT_TOOLS_CHILD=1` (meant for a headless daily-log run; this plugin starts none) it denies every `write` and `edit` except an append to `daily/<today>.md` that passes the checks. The timeout is 10 s.
- **Hooks run in every folder.** Plugin hooks merge with user and project hooks whenever the plugin is enabled (hooks docs). Once `vault_hooks` is on, SessionStart and PreToolUse fire whatever folder Claude Code starts in. None of the hooks checks the working directory. The log guard acts only on `write` and `edit` calls whose path is a daily note.
- **Tool search.** MCP tools are deferred by default. The startup text tells Claude to load the vault tools with ToolSearch first.
- **Resumed sessions.** `claude --resume`, `--continue` and forks get a short re-check list (time, `reminders.md`, waiting mail questions; for full-tier messages today's daily note, and roll-ups if the date changed), not the full reading list, because the earlier reads are already in the conversation.
- **vault-reader.** Plugin agents cannot set `permissionMode`, `hooks` or `mcpServers`, so read-only rests on its `tools` list, which names only the read tools `read`, `list`, `find`, `search`, `backlinks` and `whoami` (agents take no wildcards). That a plugin agent can use a claude.ai connector's tools by listing them is inferred from the sub-agents docs, not stated there (UNTESTED).
- **Context size.** SessionStart text is capped at 10,000 characters; the startup text is about 5 KB.

## Test status

Tested locally on Windows 11 (Git Bash sh), without touching any real configuration:

- `sh hosts/claude-code/tests/test-hooks.sh <scratch>`: 94 passed, 0 failed. Fake hook payloads for SessionStart and the PreToolUse log guard.
- `python -m unittest discover -s tools -p "test_*.py"`: 61 tests, OK.

UNTESTED (run these on a throwaway Claude Code instance, for example with `CLAUDE_CONFIG_DIR` pointing at an empty folder, and a throwaway Vault server):

- The PreToolUse log guard inside a real Claude Code session: that the matcher fires for the connector's tools, that the deny reason reaches Claude, and that Claude retries with a correct line. Only fake payloads have been run.
- That the boolean option `vault_hooks` arrives as `CLAUDE_PLUGIN_OPTION_VAULT_HOOKS=true` when on, and that a `vault_project` value set under 2.x is still passed in.
- That `vault-reader` can call the connector tools it lists.
- That user-level rules move with `CLAUDE_CONFIG_DIR`.
- Claude Code's MCP user agent behind Cloudflare bot rules.
- The hooks under macOS and Linux `sh` (dash): written for POSIX sh, only run under Git Bash's sh.
- The acceptance test itself.
