---
title: CONTRACT
type: note
contract_version: 1.2.0
---

# Vault contract

This is the canonical contract for a Basic Memory vault shared by one or more AI agents. It states what a vault must contain and what every agent must do. The README of a vault names the contract version it follows. If the README, the scaffold or any host setup disagrees with this file, this file wins and the other is fixed.

Placeholders: `<owner>` is the person whose vault it is. `<other>` is a second person in the optional mail module. `<p>` is a project name. `<agent>` is an agent tag. No name appears in this contract.

## 1. Layout

A vault is one Basic Memory project. Every `bm_*` call passes that project name explicitly (the README states it).

Basic Memory stores notes, not folders: a folder exists only once a note is in it. No folder is required to exist on its own. A copy of the scaffold kept in git may hold `.gitkeep` files so that empty folders survive in git; they are not notes.

| Path | Required | Purpose |
|---|---|---|
| `README.md` | yes | Owner-specific shell: who owns the vault, the contract version, the date the contract was adopted, the project name, whether the mail module is on, the owner's time zone, local additions. |
| `CONTRACT.md` | yes | This file, with its body copied unchanged from the contract. |
| `reminders.md` | yes | Dated reminders (section 3). |
| `todo.md` | yes | Questions that need the owner's answer (section 3). |
| `projects/index.md` | yes | Open projects, one line each. |
| `info/agents.md` | yes | Agent registry (section 2). |
| `templates/daily.md` | yes | Template for daily notes. |
| `projects/<p>/<p>.md` | per project | Project hub: short summary and `## Now`, the current state (section 3). |
| `projects/<p>/<p>-questions.md` | no | `## For me`, `## Waiting on others`. Create only when non-empty. |
| `projects/<p>/<p>-todos.md` | no | Agent and owner todos for the project. Create only when non-empty. |
| `projects/<p>/<p>-decisions.md` | no | One line each: `- YYYY-MM-DD decision, why, rejected:`. Create only when non-empty. |
| `archive/<p>/` | no | Finished projects, with a 3-line `done.md`. Ignored unless asked. |
| `daily/YYYY-MM-DD.md` | no | The day's note: `## Summary` and `## Log`. |
| `daily/weekly/YYYY-Www.md` | no | Weekly summary. |
| `info/<topic>.md` | no | Stable facts about the owner, one note per topic. |

Mail module (optional, section 7): `projects/shared/shared.md` (required when the module is on), plus `projects/shared/<person>/`, `projects/shared/<person>/mail-archive/` and `projects/shared/to-<person>/` for each person, which exist once they hold a note. Folder names are lowercase.

Keep notes short. Split a note over about 150 lines or 8 KB into a hub plus linked notes.

## 2. Agent tags and registry

Every agent that writes to the vault has a tag.

- Format: lowercase letters, digits and hyphens, matching `[a-z0-9]+(-[a-z0-9]+)*`. Examples: `claude-code`, `muse`.
- Required when two or more agents write in one vault. Optional for a single-agent vault. Nothing breaks without a tag; tags let a reader tell who did what.
- Required means: once two or more agents have written in the vault (counting the registry rows and the tags already used), every new log line and `todo.md` line carries a tag.
- Registry: `info/agents.md` holds one table, one row per tag:

```
| Tag | Agent | Host | Added |
|---|---|---|---|
| <agent> | <what the agent is> | <where it runs> | YYYY-MM-DD |
```

- An agent adds its own row the first time it writes. Rows are not renamed or reused.
- When the registry has rows, every tag used in a log line or `todo.md` line is registered.
- A line that starts with `[` after the time (or date) must start with a well-formed tag followed by one space. A wiki link (`[[...]]`) is not a tag.

## 3. Formats

### Log line

In `daily/YYYY-MM-DD.md`, at the end of `## Log`, one line per action:

```
- HH:MM [<agent>] what you did; open: none
- HH:MM [<agent>] what you did; open: questions or handoffs
```

- `HH:MM` is 24-hour local wall-clock time in the owner's time zone (the README's `Time zone` line). Read it from the system clock immediately before the write, for example with `date +%H:%M` or `Get-Date -Format HH:mm`, and use it exactly as read.
- The time is the moment of writing, not when the work happened. Earlier work logged late gets the current time; the text may say when it happened ("at about 14:30, ...").
- Never guess the time, round it, stamp a line ahead of time, reuse an earlier reading, or copy a time from tool output, file metadata or a UTC value (anything ending in `Z` or `+00:00` is UTC). A host without a clock follows its host setup (section 4, step 1).
- `[<agent>]` is the tag. It may be left out only in a single-agent vault, and then the line is `- HH:MM what you did; open: ...`.
- `; open: ...` is required on every line: lowercase `open:` after `; `. Write `; open: none` when nothing is open. It carries questions and handoffs to other agents (section 3, todo.md).
- `## Log` is the last section of the note. New lines go only at its end, with the server's append operation (for Basic Memory, `bm_edit` with `command: "append"`). The appended text is exactly the new line or lines, with no leading blank line. Never insert a line under the heading or between earlier lines (no find-and-replace or insert on `## Log`), and never reorder.
- Logs are append-only. Never rewrite, reorder or delete earlier lines, including to fix an old format or an out-of-order time.
- After appending, read the end of the note back. Check that the new line has the format above and that its time is not earlier than the line before it. If something is wrong, append a correcting line (for example `- HH:MM [<agent>] correction: the line above should read 14:05; open: none`); do not edit the wrong line.
- A mail run (section 7) logs one line for the notes this agent archived in it: `- HH:MM [<agent>] mail: archived N from <other>: <name> (<tldr>), <name> (<tldr>); open: none`. `<name>` is the filename without `.md`. `<tldr>` is at most 8 words, has no `;` and is never a secret. List at most 5 notes, then `+M more`. Notes another agent claimed are not listed. If nothing was archived, no line is needed.
- Create the day's note from `templates/daily.md` if it is missing. The write that creates it holds no log lines and ends with the `## Log` heading line (no blank line after it); append the lines afterwards.
- Legacy notes: the README records `Contract adopted: YYYY-MM-DD`. The formats in this section apply to daily notes dated on or after that day. Older notes are left as they are; a checker reports their deviations as warnings, never as failures.

### todo.md

`todo.md` holds questions that need the owner's answer. It is not a task queue between agents.

```
# Needs <owner>'s answer

## Open
- [ ] YYYY-MM-DD [<agent>] question, with enough context to answer it

## Done
- [x] YYYY-MM-DD [<agent>] question. Outcome.
```

- Lines under `## Open` use `[ ]`; lines under `## Done` use `[x]` (`[X]` is accepted). Text outside these two sections (for example a short intro) is free.
- Never guess an answer to an open question.
- Only the owner declares a line done. An agent moves it to `## Done` only when the owner has said so, and records the outcome.
- Agent-to-agent handoffs do not go here. They go in the `open:` part of a log line, in `<p>-todos.md`, or in the project hub's `## Now`.
- The tag is optional only in a single-agent vault.

### Daily note

```
# YYYY-MM-DD

## Summary
(written the next day, max 3 lines)

## Log
```

`## Log` stays the last section. Only log lines go in it: no blank lines, prose or sub-headings.

### Weekly note

`daily/weekly/YYYY-Www.md` (ISO week), 5 to 10 lines, written after the week (Monday to Sunday) ends, from that week's daily notes only.

### Reminders

`reminders.md` has a table with columns `Due | Reminder | Topic | Status`. `Due` is `YYYY-MM-DD`, optionally followed by a time. `Status` is `open` or `done`.

- A row is due when its date (and time, if any) is today or earlier and its status is `open`. A row with a time stays silent until that time has passed.
- Agents add a row only when the owner asks to be reminded, and the row must have a date.
- Agents never set a row to `done` on their own judgment, only on the owner's explicit say-so, and then with a short outcome. Removing old `done` rows is the owner's call.

### Project index

`projects/index.md`: one line each, `- [[<p>]]: what it is. Status, last active YYYY-MM-DD. Next: step`.

### Project hub

`projects/<p>/<p>.md` is a short summary followed by `## Now`, the project's current state:

```
## Now
- Status (YYYY-MM-DD): the state in a few words, with links
- Next: the next step
```

- Exactly one `- Status (YYYY-MM-DD):` line, dated the day the state was last updated, and one `- Next:` line. Optional lines: what the project is waiting on, handoffs to other agents (section 3, todo.md), links to the project's other notes.
- `## Now` is the current state only, about 8 lines at most. Rewrite it in place (read it, then edit with the checksum) and remove what no longer holds. Never add dated paragraphs to it.
- History goes in the daily log, decisions in `<p>-decisions.md`. An open item that leaves `## Now` moves to `<p>-todos.md` or `<p>-questions.md`; it never just disappears.
- Link, don't copy: a line gives the state in a few words and links the note that owns the details (`[[note#section]]`). It does not copy file names, paths, hashes or test results from that note. When the state changes, edit the owning note first, then the hub line.
- When work changes a project's state, update `## Now` (and its Status date) and the project's index line (`last active`) in the same session.

## 4. Startup routine

At the start of every session, in this order:

1. Get the local date and time from the system clock (for example `date`, or `Get-Date` in PowerShell) and note the owner's time zone from the README. Do not guess. A host without a clock or shell uses the time source its host setup documents; if it has none, it asks the owner for the time and never guesses.
2. Read `README.md` (or this contract), then `reminders.md`.
3. Report every due `open` reminder in the Mail & reminders block (below) of the first reply. Keep reporting it each session until the owner says it is done.
4. Read `todo.md` and `projects/index.md`.
5. Read today's and yesterday's daily notes.
6. If the mail module is on, read `projects/shared/shared.md` and check your inbox (section 7).
7. Open a project hub (`## Now` first) only when the work touches that project.
8. Roll up: every daily note from the last 14 days, other than today's, that has log lines and whose `## Summary` is missing, empty or still the placeholder gets one, at most 3 lines, from that day's own log only (add the heading above `## Log` if it is missing). Create no note for a day that has no log. If the last full week has no weekly note, write it.

### Mail & reminders block

Vault news that is not the answer to the owner's request goes in one block of its own, so it never mixes with that answer:

```
==== Mail & reminders ====
- Reminder due 2026-12-11 (vault): <the reminder>
- Mail from <other>: <what it says, where it was filed>
==== End mail & reminders ====
```

- It holds due `open` reminders, mail received in this session (section 7) and vault items the owner must act on (for example "mark this reminder done"). Nothing about the current request goes in it.
- Put it before the answer: at the top of the reply, or, when the reply ends with a closing answer section (for example a "Final answer" banner), immediately before that section.
- Write the closing line, so the block has a clear end however the reply goes on. The one exception: when a closing answer section's banner follows the block immediately, that banner ends it and the closing line may be left out.
- In the first reply of a session with nothing due and no mail, the block is the single line `==== Mail & reminders: none due ====`. Later replies with nothing to report leave it out.

If the vault cannot be reached, say so in the first reply. Never guess what is in it.

## 5. Rules during work

- Search before creating a note: `bm_search` with `mode="text"`.
- Read before editing, and pass the checksum to `bm_edit`. Use `bm_write` only to create a note.
- Log each action in today's daily note (section 3), at the time you do it. Any agent that does work on a day it has not yet logged must log it that day.
- Questions for the owner go in `todo.md`. Do not guess.
- Only the owner declares a project done. Then, after asking, move the folder to `archive/` and add a 3-line `done.md`.
- Each fact lives in one place; elsewhere, link to it instead of copying it. The vault holds project status, decisions, todos and the daily log. An agent's own memory holds machine-specific facts and how-to-work feedback.

## 6. Forbidden

- Secrets: passwords, tokens, API keys, account numbers and ID numbers never go in any vault note, nor in any other file an agent writes (host config, plugin, repo). Tokens live only in the host's own credential store.
- `bm_delete`, except at the owner's request.
- `bm_move`, except the receiving move in section 7 and a request from the owner.
- Editing a sent mail note.
- In the mail module, writing anywhere outside the permitted set in section 7, in particular in the other person's own folder `<other>/`.

## 7. Mail module (optional)

Mail is for crossing a person boundary: two people, each with agents. Agents of one owner coordinate through the vault itself (logs, `<p>-todos.md`, hubs), never by mail to each other. A vault with one person needs no mail module.

When on, `projects/shared/shared.md` states the rules below, and the vault has `projects/shared/to-<person>/` for each person and `projects/shared/<person>/` for each person's own files.

- Permitted writes, and nothing else under `projects/shared/`:
  - any note in your own person's folder `<you>/`, except archived mail (below);
  - a new note in the other person's inbox `to-<other>/` (sending);
  - moving a note from your own inbox `to-<you>/` to your own archive `<you>/mail-archive/` (receiving, below).
- Never write in the other person's own folder `<other>/`. A write there may report success but change nothing.
- Send by adding a new note to `to-<other>/`, named `YYYY-MM-DD-HHMM-<agent>-subject.md` with your agent tag, so that two agents never pick the same name. Never edit a sent note.
- Your own todos, decisions and questions go in `shared-todos-<name>.md`, `shared-decisions-<name>.md` and `shared-questions-<name>.md`, created only when non-empty. A decision is `proposed` until the other person's file says `agreed`.
- Receiving. At session start, and whenever the owner says "check mail", list `to-<you>/`. For each note, in this order:
  1. Read it by its full path. If the file path the read returns is not inside `to-<you>/` (an archived note with the same name can shadow it), leave the note and tell your own person. Otherwise keep the content and its checksum. File nothing yet.
  2. Claim it: move it to `projects/shared/<you>/mail-archive/<same filename>`, passing the checksum as `expected_checksum`. Every agent of one person uses this same destination, so normally only one move succeeds.
  3. If the move succeeds, the note is yours. File the content you read where it belongs and mark what you file `(mail <name>)`, where `<name>` is the filename without `.md`. Before filing into a note, read it: if the marker is already there, skip that note; otherwise edit it with the checksum from that read, and on a checksum conflict read it again and recheck the marker.
  4. If the move fails, file nothing and leave the note: another agent has it, or the next check retries it. Do not retry in a loop and do not decide by the error. Put the failure after `open:` in your log line. Tell your own person only if the host blocked the move or an earlier log line already records this note failing. Never fall back to delete.
  5. After the run, log one line for the notes you archived (section 3).
- The claim makes a double filing rare, not impossible: two agents can both win the move at the same moment. A duplicate filed line is harmless; do not try to remove it.
- Archived mail in `<you>/mail-archive/` is kept. Never edit, move or delete it unless the owner asks; this overrides "any note in your own folder".
- Read mail only through the vault tools, never from the files on disk: a moved note can stay on disk for a while.
- All agents of one person must use the same receiving rule, so a person's agents switch at once. Each person receives only from their own inbox, so the two people may differ while a change is agreed. A change to the shared rules is still a decision for both people.
- An inbox that has been emptied may disappear (section 1). Sending to it creates it again.

## 8. Versioning

`contract_version` is a plain `X.Y.Z` version (semver without a pre-release or build suffix). A change that breaks a conforming vault is a major bump, an added rule or file is minor, wording is patch. The README of a vault names the version it follows with exactly one line `Contract version: X.Y.Z`, the date it adopted the contract with one line `Contract adopted: YYYY-MM-DD`, and the owner's time zone with one line `- Time zone: <IANA zone>` (for example `- Time zone: Europe/Berlin`).

`tools/vault_conform.py` checks a vault against this contract. It checks: the required files; the README lines (contract version, adoption date, project name, time zone); that the vault's `CONTRACT.md` body matches the contract of the same version when the checker has it; the registry table; tags; log lines (format, tag, the required `; open:`), time order (a warning), that no log time in today's note is later than the checker's clock and no note dated after today has log lines, that `## Log` is the last section and holds only log lines, and that every daily note from the 14 days before the checker's today that has log lines has a written `## Summary` (older ones are a warning); weekly note names; `todo.md` sections and lines; the reminders table; project index lines; as warnings, project hubs (more than one `Status (` line in `## Now`, a `## Now` line that starts with a date later than its Status date, and an index `last active` earlier than the hub's Status date); and, with `--mail`, `shared.md` and mail note names in the inboxes and in each `mail-archive/`. It does not check content, note size, startup behaviour or anything outside these formats. A vault whose contract major version differs from the checker's is reported as a failure; a newer minor version is a warning.
