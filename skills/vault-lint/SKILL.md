---
name: vault-lint
description: Weekly health check of the vault over MCP. Reports layout, frontmatter and rollup problems. Does not fix anything.
---

Check the health of my vault: the `vault` MCP server, a Vault server (tools `read`, `list`, `find`, `search`, `write`, `edit`, `move`, `delete`, `backlinks`, `whoami`, under the server's prefix, for example `mcp__claude_ai_vault__read`; load with ToolSearch if deferred; no `project` argument). Use `find` (`folder`, `with_frontmatter: true`, `limit: 500`, and `cursor` for the next page), `list`, `read` and `backlinks`. The local repo and `scripts/vault-lint.py` are the old layout: do not use them. If the vault cannot be reached, say so and stop.

**Paths.** Every path below is relative to my vault root. Find it once: `list` with no folder; if `README.md` or `todo.md` is there, the root is empty; otherwise it is my user folder, `<user>/`, with `<user>` from `whoami`. If neither holds them, ask me. Put the root in front of every path you pass to a tool. Folders under `@<alias>/` belong to other people. Check only my own tree, never `@<alias>/`.

Format rules (log lines, `todo.md`, reminders, README lines) are not checked here: they are in `CONTRACT.md` at the vault root, and `tools/vault_conform.py` in this plugin checks them against a local copy of the vault.

Layout: `projects/<p>/`, `archive/<p>/`, `info/`, `daily/`, `daily/weekly/`, root `README.md`, `todo.md`, `reminders.md`. Only hub notes have a `## Now`. The files the contract defines (`README.md`, `CONTRACT.md`, `todo.md`, `reminders.md`, `info/agents.md`, `projects/index.md`, `templates/`, daily and weekly notes) have their own formats and are skipped by the frontmatter checks below. `mail/` (the mail module) is not a project and its notes have their own formats: skip it. A leftover `projects/shared/` is retired: report it once as content to move into project folders. Report:
- every note in `projects/`, `archive/`, `info/` that does not have exactly one of `work`/`personal` in `tags`; notes in `projects/` and `archive/<p>/` without `project: <p>`;
- every `projects/<p>/` missing `<p>.md` (`<p>-questions.md`, `<p>-todos.md` and `<p>-decisions.md` are created only when non-empty, so a missing one is fine), or not listed exactly once in `projects/index.md` (and index lines with no folder); hubs without `## Now`;
- every `archive/<p>/` without `done.md` having exactly 3 body lines, or with notes not `status: archived`;
- daily notes from the 14 days before today that have log lines but no written `## Summary` (the template placeholder counts as missing; older ones are a warning); completed ISO weeks (Monday to Sunday) without `daily/weekly/YYYY-Www.md`;
- missing `date`/`tags`/`status` frontmatter; notes over about 150 lines or 8 KB; notes nobody links to; stale `status: active` hubs;
- any file still present at the retired root paths `index.md`, `decisions.md`, `questions.md`.

A reference implementation of these checks is `skills/vault/weekly-review.py` in the migration deliverables; use it only if I give you its location. Report only: do not edit, move or delete anything. For each finding suggest the fix in one line (for example "split into hub + linked notes", "add `## Summary`") and ask which ones to apply.
