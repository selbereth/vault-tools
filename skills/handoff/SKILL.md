---
name: handoff
description: End-of-session handoff. Update the vault (daily log, project hub Now, questions/todos/decisions, projects index).
---

Do the end-of-session handoff for my vault: the `vault` MCP server, Basic Memory project `memory` (tools `mcp__claude_ai_vault__bm_*`; load with ToolSearch if deferred; always pass `project: "memory"`). Follow `README.md` in the vault and the project's `AGENTS.md` if there is one. Writes through MCP land on the server directly; there is nothing to commit. Do not touch any local copy of the vault, nor the retired `index.md`, `decisions.md`, `questions.md`.

1. `bm_project(command="recent", project="memory")` to see what changed this session. Read every note you are about to edit first (`bm_read`; I edit by hand too) and pass its checksum to `bm_edit`/`bm_write`.
2. Daily log: add entries under `## Log` in `daily/YYYY-MM-DD.md` (create it if missing), one line each: `- HH:MM [work|personal] [agent] note`, with a link to the project hub. No bullet cap. Append only; never rewrite earlier entries.
3. Project hub `projects/<p>/<p>.md`: update `## Now` (Status with today's date, what works, what does not, committed or not; Next step). Leave the two pointer lines (`Open questions: see [[<p>-questions]]`, `Decisions: see [[<p>-decisions]]`) as they are. Do not append history.
4. New questions: `<p>-questions.md` under `## For me` or `## Waiting on others` (who, when, ticket). New todos: `<p>-todos.md`; mark finished ones done (I cannot tick them). New decisions: `<p>-decisions.md` as `- YYYY-MM-DD decision, why, rejected:`.
5. Refresh the project's one line in `projects/index.md` if its state changed. Only I declare a project done; ask before moving anything to `archive/`.
6. Questions for me: `todo.md` under `## Needs my answer`, as `- [ ] YYYY-MM-DD [agent] question, context`.
7. Check the notes you touched: exactly one of `work`/`personal` in `tags`, `project: <p>` set, hub under about 150 lines or 8 KB.
8. Reply with 3 to 5 lines: what you updated, what is NOT committed in the code repos, and the next step.

Never write secrets into notes. Never delete or move notes without asking. Never add a Co-Authored-By or any Claude/Anthropic attribution line to commits.

Extra instructions from me: $ARGUMENTS
