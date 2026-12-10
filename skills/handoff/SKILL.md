---
name: handoff
description: End-of-session handoff. Update the vault (daily log, project hub Now, questions/todos/decisions, projects index).
---

Do the end-of-session handoff for my vault: the `vault` MCP server, Basic Memory project `memory` (tools `mcp__claude_ai_vault__bm_*`; load with ToolSearch if deferred; always pass `project: "memory"`). Follow `README.md` in the vault, `CONTRACT.md` at the vault root if there is one (it wins over this skill), and the project's `AGENTS.md` if there is one. Writes through MCP land on the server directly; there is nothing to commit. Do not touch any local copy of the vault, nor the retired `index.md`, `decisions.md`, `questions.md`.

1. `bm_project(command="recent", project="memory")` to see what changed this session. Read every note you are about to edit first (`bm_read`; I edit by hand too) and pass its checksum to `bm_edit`/`bm_write`.
2. Daily log: read the clock right before the write (`date +%H:%M` or `Get-Date -Format HH:mm`) and use that time exactly; never guess, round or reuse an earlier reading. Add one line per action at the end of `## Log` in `daily/YYYY-MM-DD.md` with `bm_edit` `command: "append"`, no leading blank line: `- HH:MM [<agent>] note; open: none`, or the open questions after `open:`, with a link to the project hub. `<agent>` is your agent tag (for example `claude-code`). If `info/agents.md` has no row for it, add your row (`| <agent> | <what you are> | <host> | YYYY-MM-DD |`) before the first log line. If the note is missing, create it from `templates/daily.md` ending with the `## Log` heading line, then append. No bullet cap. Never rewrite, reorder or insert between earlier lines. Then read the end of the note back; if a line is wrong, append a correcting line, never edit the wrong one.
3. Project hub `projects/<p>/<p>.md`: rewrite `## Now` in place as the current state (CONTRACT.md section 3, Project hub): one `- Status (YYYY-MM-DD):` line with today's date (what works, what does not, committed or not), one `- Next:` line, about 8 lines at most. Remove what no longer holds; move open items that leave it to `<p>-todos.md` or `<p>-questions.md`. Link the note that owns a detail instead of copying it. Leave the two pointer lines (`Open questions: see [[<p>-questions]]`, `Decisions: see [[<p>-decisions]]`) as they are. Do not append history.
4. New questions: `<p>-questions.md` under `## For me` or `## Waiting on others` (who, when, ticket). New todos: `<p>-todos.md`; mark finished ones done (I cannot tick them). New decisions: `<p>-decisions.md` as `- YYYY-MM-DD decision, why, rejected:`.
5. Refresh the project's one line in `projects/index.md` if its state changed, including `last active`. Only I declare a project done; ask before moving anything to `archive/`.
6. Questions for me: `todo.md` (heading `# Needs <owner>'s answer`) under `## Open`, as `- [ ] YYYY-MM-DD [<agent>] question, context`. Only I declare one answered; then move it to `## Done` as `- [x] YYYY-MM-DD [<agent>] question. Outcome.` If `todo.md` does not have these headings yet (an older vault, for example `## Needs my answer`), add the line under the heading it has and do not restructure the file; adding the headings needs my yes (`MIGRATION.md` step 5).
7. Check the project notes you touched in `projects/<p>/`: exactly one of `work`/`personal` in `tags`, `project: <p>` set, hub under about 150 lines or 8 KB. Daily notes, `todo.md` and the other files the contract defines do not carry these.
8. Reply with 3 to 5 lines: what you updated, what is NOT committed in the code repos, and the next step.

Never write secrets into notes. Never delete or move notes without asking. Never add a Co-Authored-By or any Claude/Anthropic attribution line to commits.

Extra instructions from me: $ARGUMENTS
