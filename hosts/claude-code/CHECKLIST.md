# Claude Code setup checklist

Host: Claude Code (CLI, and the IDE and desktop surfaces that load the same plugins). Agent tag: `claude-code`.

Outcome, the same for every host: the agent is connected to the vault, has read the contract, and follows the startup routine in every session.

Mechanism, all of it Claude Code's own:

| Piece | What it does | Claude Code feature |
|---|---|---|
| claude.ai connector `vault` (or `claude mcp add`) | Connects the vault MCP server; holds the URL and token | claude.ai connectors in Claude Code, or a user-scope MCP server |
| Plugin `vault-tools` (this repository) | Bundles everything below | Plugins, installed from the `selbereth` marketplace |
| `hooks/hooks.json` + `hooks/vault-hook.sh` | SessionStart prints the local date, time and time zone, today's and yesterday's daily note paths, and the startup reading list on a new session or `/clear` (a re-check list on `--resume`/`--continue`/fork, a short reminder after compaction); PreToolUse denies daily-note writes that break the log rules (see "Log guard" under Gotchas); Stop reminds once to update the vault after file edits. All three do nothing until the plugin option `vault_project` is set | Plugin hooks, plugin option |
| `agents/vault-reader.md` | Read-only vault lookups on Haiku | Plugin subagent |
| `skills/` | `handoff`, `check-mail`, `vault-lint` | Plugin skills |
| `~/.claude/rules/vault.md` (optional) | Short standing pointer: the project, the tag, "CONTRACT.md wins", say so if the vault is unreachable. No rules text is copied into it and it holds no secrets | A user-level rule file (a plugin cannot ship CLAUDE.md) |

The rules themselves stay in the vault's `CONTRACT.md`. The plugin only wires Claude Code to it.

**Rule loading.** Claude Code gets the contract through the plugin's SessionStart reading list, which has the agent read `CONTRACT.md` from the vault at the start of every session, and optionally through the pointer rule file `~/.claude/rules/vault.md` (copied by hand from `vault-rules.md`). No `@import` line in `~/.claude/CLAUDE.md` is needed: Claude Code reads `AGENTS.md` only per project, not user-wide, and a separate rule file edits nothing that exists. If you prefer an import, put a copy of the pointer somewhere stable and add a line `@<path to that file>` to `~/.claude/CLAUDE.md` yourself (UTF-8 without BOM), instead of the rule file; do not use both, or the pointer loads twice.

Sources (fetched 2026-12-09): plugin manifest, userConfig, `${user_config.*}`, `CLAUDE_PLUGIN_OPTION_<KEY>`, `CLAUDE_PLUGIN_DATA` and "a CLAUDE.md at the plugin root isn't loaded": https://code.claude.com/docs/en/plugins-reference. Hooks (shell form, Git Bash, SessionStart sources `startup`, `resume`, `clear`, `compact`, `fork` and stdout, Stop `stop_hook_active` and `decision: block`; PreToolUse input `tool_name`/`tool_input`, deny with exit 0 and `hookSpecificOutput.permissionDecision: "deny"` plus `permissionDecisionReason`, unanchored regular-expression matchers, MCP tools named `mcp__<server>__<tool>`; plugin hooks merge with user and project hooks "when the plugin is enabled"): https://code.claude.com/docs/en/hooks. Subagent frontmatter and plugin-agent limits: https://code.claude.com/docs/en/sub-agents. User-level rules in `~/.claude/rules/` load in every project: https://code.claude.com/docs/en/memory. claude.ai connector tool names `mcp__claude_ai_<name>__<tool>`, scope precedence, 401 handling: https://code.claude.com/docs/en/mcp.

## Before you start

- On Windows: Git for Windows. The hooks are POSIX sh and run through Git Bash. Without Git Bash, Claude Code runs hook commands in PowerShell, `sh` is not found, and the startup list and reminder silently do not appear (non-blocking hook error).
- The vault reachable from Claude Code: a claude.ai connector named `vault` on the account you sign in with, or, without a connector, the server's MCP endpoint (Basic Memory Streamable HTTP, usually ending in `/mcp`) and a token for it.
- The vault's Basic Memory project name (the vault README states it). The vault has `CONTRACT.md` at its root (see `contract/` in this repo).
- Your agent tag `claude-code` is in the vault's `info/agents.md`, or the agent adds it the first time it writes (CONTRACT.md section 2).
- If you already have hand-made vault hooks or a CLAUDE.md vault block, read "Existing setups" under Gotchas first.

## Steps

1. **Connect the vault.** With a claude.ai connector named `vault`, nothing to do: Claude Code loads it when you sign in with that account. Without one, add the server at user scope, for example `claude mcp add --transport http --scope user vault https://<your-server>/mcp --header "Authorization: Bearer <token>"` (see "Where the token lives").
2. **Install the plugin:** in Claude Code run `/plugin marketplace add selbereth/claude-plugins`, then `/plugin install vault-tools@selbereth`.
3. **Turn on the hooks:** set the plugin option `vault_project` to the vault's project name, with `/plugin` (configure `vault-tools`) or `claude plugin configure vault-tools@selbereth`. Until it is set, the hooks do nothing and only the skills work.
4. **Optional pointer rule:** copy `hosts/claude-code/vault-rules.md` to `~/.claude/rules/vault.md` and replace `{{PROJECT}}` with the project name. Save it as UTF-8 without BOM.
5. **Restart Claude Code.** Hooks, MCP servers and rules load at session start.
6. **Check the connection.** Run `/mcp`: the vault server shows as connected (`claude.ai vault`, or `vault` if you added it yourself). If it shows failed, see Gotchas (401/403, bot protection). Run `/plugin` and check there are no errors for `vault-tools`.
7. **Optional: allow the read tools without prompts.** Add `mcp__claude_ai_vault__bm_read`, `__bm_search`, `__bm_list` (same prefix) to your allow rules with `/permissions`, so the startup reads do not stop for approval. Leave writes on ask if you prefer.
8. **Run the acceptance test** (next section).

## Acceptance test

Follow [../ACCEPTANCE.md](../ACCEPTANCE.md) step by step, on a test vault or a copy (the test writes to the vault), sending each request there as its own message. Claude Code specifics only:

- "Fresh session" means a new `claude` in any project folder: not `claude --resume`, not `--continue`, not a fork. A resumed session gets only the short re-check list, so it does not count.
- For check 1, Claude should read `README.md`, `CONTRACT.md` and `reminders.md` through the vault's `bm_*` tools before its first reply.
- For check 2 you can also ask `Use the vault-reader agent to read info/agents.md` to exercise the subagent.
- For check 3 the tag is `claude-code`, and the time comes from `date`. The log guard (below) denies the append if the line is malformed or its time is off by more than 3 minutes; a deny followed by a correct retry still passes.

If check 1 fails, startup did not run: check that `vault_project` is set, that `/hooks` lists the vault-tools SessionStart hook, and Git Bash on Windows, and run `claude --debug` to see the hook output. Fix, then repeat in another fresh session.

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
- **Windows paths.** Vault paths use forward slashes on every OS (`daily/2026-01-31.md`). Hook commands get forward-slash plugin paths on Windows in shell form, and the hook script quotes them, so paths with spaces work. Transcript paths arrive JSON-escaped; the hook unescapes them (tested).
- **Windows without Git Bash.** See "Before you start". If Git Bash is installed somewhere Claude Code does not find, set `CLAUDE_CODE_GIT_BASH_PATH` to its `bash.exe`.
- **Why POSIX sh for the hooks.** hooks.json cannot branch per OS. Exec form needs one executable name on every OS, and `python3` is not on PATH on many Windows machines, while Node is not required by the native Claude Code installer. Shell form runs `sh -c` on macOS and Linux and Git Bash on Windows, so one sh script covers all three, at the cost of needing Git for Windows. Keep `vault-hook.sh` with LF line endings (`.gitattributes` does); a CRLF checkout breaks it under sh.
- **Existing setups.** Remove hand-made vault hooks and CLAUDE.md vault blocks before setting `vault_project`, or the startup list and reminders appear twice. Claude Code connects one definition per endpoint (local > project > user scope > claude.ai connector, matched by URL; mcp docs). A `claude mcp add` server at the same URL as the connector wins, and the tools are then `mcp__<name>__bm_*`.
- **Tool names.** The skills and `vault-reader` name `mcp__claude_ai_vault__bm_*`; the skills always use project `memory`, so set `vault_project` to `memory` for now. The hooks match any `mcp__*__bm_edit`/`bm_write`, so they work with any server name. With a server added as `vault` through `claude mcp add`, the tools are `mcp__vault__bm_*`: the skills still work when Claude maps the name, but `vault-reader` has no vault tools and says the vault could not be reached.
- **Log guard (PreToolUse).** The hook matches `^mcp__.*__bm_(edit|write)$`, so it covers any connection to a Basic Memory server. It acts only on daily notes (`daily/YYYY-MM-DD[.md]`, with or without a project prefix or `memory://`) of the vault project: a call whose `project` (or `<project>/` prefix on the identifier) is not the plugin's `vault_project` option, plain or as `<workspace>/<project>`, passes untouched, and with the option unset the guard does nothing (a project given by its UUID also passes; the guard cannot map it). A JSON `null` identifier counts as absent (`directory` plus `title` are used). It denies, with the current local time and the correct format in the reason:
  - a bare `YYYY-MM-DD` identifier, in the vault project only: Basic Memory resolves it as a title in any folder, so the hook cannot tell a daily note from another note with a date title; the reason asks for the path (`daily/YYYY-MM-DD.md`, or the other note's folder path), and a retry by path passes;
  - `bm_edit` with any command other than `append`, except the Summary roll-up edits (`replace_section` on `Summary`, `find_replace` of the template placeholder, `insert_before_section` on `Log` that adds a `## Summary` heading), which must hold no headings or log lines;
  - an append to a daily note other than today's (local date);
  - empty content, content starting with a blank line or whitespace, or a blank line inside it or at its end (one final newline is fine), because the next append would land after that blank line;
  - any appended line that is not `- HH:MM [tag] text; open: ...` (`; open:` lowercase with text after it). The tag is required here although CONTRACT.md section 3 lets a single-agent vault leave it out: this agent always has the tag `claude-code`, so an untagged line from it is a mistake;
  - a line whose HH:MM is more than 3 minutes from the local clock (both directions, no wrap past midnight: at 00:01 a 23:59 line is 1438 minutes off, and the right line is `- 00:01 ...` in the new day's note), or times going backwards within one append;
  - `bm_write` on a daily note with `overwrite: true` or `expected_checksum` (a replace), or whose content has anything after the `## Log` heading line, a blank line included; a JSON `null` checksum counts as absent.
  It cannot see the note, so it does not compare with the line already above; the read-back in CONTRACT.md section 3 covers that. The clock is this machine's: if the vault README's `Time zone` differs from the machine's zone, every correct line is denied, which is the intended signal to fix one of them. With `VAULT_TOOLS_CHILD=1` in its environment (meant for a headless daily-log run; this plugin starts none) the guard runs in a strict form: it denies every `bm_edit` and `bm_write` except an `append` to `daily/<today>.md` in the vault project whose lines pass the checks above. About 2 s per vault write under Git Bash on Windows (measured once); the timeout is 10 s.
- **Hooks run in every folder.** Plugin hooks merge with user and project hooks whenever the plugin is enabled (hooks docs). Once `vault_project` is set, SessionStart, PreToolUse and Stop fire whatever folder Claude Code starts in. None of the hooks checks the working directory. The log guard acts only on the vault project's daily notes, so other Basic Memory projects are not affected.
- **Stop reminder.** It fires only when a file outside any `.claude` folder was edited (Edit, Write, MultiEdit, NotebookEdit) after the last vault write, and only once per new edit; it never fires when Claude is already continuing from a Stop hook. Claude may answer "nothing worth logging" and stop. It reads the session transcript, which Claude Code writes asynchronously, so a write in the very last moment can be missed; vault writes made inside a subagent are not seen. It counts a vault write through any server (`__bm_write`/`__bm_edit` suffix), including one that was denied or failed.
- **Tool search.** MCP tools are deferred by default. The startup text tells Claude to load the bm_* tools with ToolSearch first.
- **Resumed sessions.** `claude --resume`, `--continue` and forks get a short re-check list (time, `reminders.md`, today's daily note, roll-ups if the date changed), not the full reading list, because the earlier reads are already in the conversation.
- **vault-reader.** Plugin agents cannot set `permissionMode`, `hooks` or `mcpServers`, so read-only rests on its `tools` list, which names only the read tools `mcp__claude_ai_vault__bm_{read,search,list,find,context}` (agents take no wildcards). That a plugin agent can use a claude.ai connector's tools by listing them is inferred from the sub-agents docs, not stated there (UNTESTED).
- **Context size.** SessionStart text is capped at 10,000 characters; the reading list is about 1 KB.

## Test status

Tested locally on Windows 11 (Git Bash sh), without touching any real configuration:

- `sh hosts/claude-code/tests/test-hooks.sh <scratch>`: 96 passed, 0 failed. Fake hook payloads for SessionStart (startup, compact, resume, fork, clock, zone and today's/yesterday's note paths with a month boundary, silent without `vault_project` and in a headless run), Stop (edit then no vault write blocks with valid JSON; reminds once; vault write after edit, any tool prefix, `stop_hook_active` true, edits under `.claude`, no edits, missing transcript, no plugin data folder, no `vault_project`, headless run: silent; transcript path with spaces and escaped backslashes) and the PreToolUse log guard (good appends; denies for off-clock, UTC-like or future stamps, times going backwards, blank lines, missing or capitalised `open:`, no time, no tag, empty content, non-append commands, other days' notes, Summary edits carrying log lines, bad `bm_write`; allowed Summary roll-ups; other notes, weekly notes, other projects, unset `vault_project` and `bm_read` ignored; valid deny JSON; the strict headless form).
- `python -m unittest discover -s tools -p "test_*.py"`: 55 tests, OK.

UNTESTED (run these on a throwaway Claude Code instance, for example with `CLAUDE_CONFIG_DIR` pointing at an empty folder, and a throwaway Basic Memory server):

- The PreToolUse log guard inside a real Claude Code session: that the matcher fires for the connector's tools, that the deny reason reaches Claude, and that Claude retries with a correct line. Only fake payloads have been run.
- That `CLAUDE_PLUGIN_OPTION_VAULT_PROJECT` is empty or unset when the optional option is not configured, so the hooks stay silent after an update.
- That `vault-reader` can call the connector tools it lists, and that `${user_config.vault_project}` is substituted in a plugin agent.
- That user-level rules move with `CLAUDE_CONFIG_DIR`.
- Claude Code's MCP user agent behind Cloudflare bot rules.
- The hooks under macOS and Linux `sh` (dash): written for POSIX sh, only run under Git Bash's sh.
- The acceptance test itself.
