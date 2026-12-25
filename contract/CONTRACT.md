---
title: CONTRACT
type: note
contract_version: 1.5.0
---

# Vault contract

This is the canonical contract for a vault on a Vault server, shared by one or more AI agents. It states what a vault must contain and what every agent must do. The README of a vault names the contract version it follows. If the README, the scaffold or any host setup disagrees with this file, this file wins and the other is fixed.

Placeholders: `<owner>` is the person whose vault it is. `<other>` is a second person in the optional mail module. `<p>` is a project name. `<agent>` is an agent tag. No name appears in this contract.

## 1. Layout

A vault is one person's note tree on a Vault server, reached over MCP with `read`, `list`, `find`, `search`, `write`, `edit`, `move`, `delete`, `backlinks` and `whoami`. Notes are addressed by path. No tool needs a `project` argument.

**Vault root.** Every path in this contract is relative to the vault root, the folder that holds `README.md`. Depending on the connection it is the server's root or the person's user folder. Find it once per session: `list` with no folder; if `README.md` or `todo.md` is there, the root is empty; otherwise it is `<user>/`, with `<user>` from `whoami`. Put the root in front of every path passed to a tool. Folders under `@<alias>/` are another person's vault.

A folder need not exist until a note is in it. No folder is required to exist on its own. A copy of the scaffold kept in git may hold `.gitkeep` files so that empty folders survive in git; they are not notes.

| Path | Required | Purpose |
|---|---|---|
| `README.md` | yes | Owner-specific shell: who owns the vault, the contract version, the date the contract was adopted, whether the mail module is on, the owner's time zone, local additions. |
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

In `daily/YYYY-MM-DD.md`, at the end of `## Log`, log lines as section 4 (Tiers) says:

```
- HH:MM [<agent>] what you did; open: none
- HH:MM [<agent>] what you did; open: questions or handoffs
```

- `HH:MM` is 24-hour local wall-clock time in the owner's time zone (the README's `Time zone` line). Read it from the system clock immediately before the write, for example with `date +%H:%M` or `Get-Date -Format HH:mm`, and use it exactly as read.
- The time is the moment of writing, not when the work happened. Earlier work logged late gets the current time; the text may say when it happened ("at about 14:30, ...").
- Never guess the time, round it, stamp a line ahead of time, reuse an earlier reading, or copy a time from tool output, file metadata or a UTC value (anything ending in `Z` or `+00:00` is UTC). A host without a clock follows its host setup (section 4, step 1).
- `[<agent>]` is the tag. It may be left out only in a single-agent vault, and then the line is `- HH:MM what you did; open: ...`.
- `; open: ...` is required on every line: lowercase `open:` after `; `. Write `; open: none` when nothing is open. It carries questions and handoffs to other agents (section 3, todo.md).
- `## Log` is the last section of the note. New lines go only at its end, with the server's append operation (`write` with `append: true`). The appended text is exactly the new line or lines, with no leading blank line. Never insert a line under the heading or between earlier lines (no `edit` inside `## Log`), and never reorder.
- Logs are append-only. Never rewrite, reorder or delete earlier lines, including to fix an old format or an out-of-order time.
- After appending, read the end of the note back. Check that the new line has the format above and that its time is not earlier than the line before it. If something is wrong, append a correcting line (for example `- HH:MM [<agent>] correction: the line above should read 14:05; open: none`); do not edit the wrong line.
- A mail run (section 7) logs one line for the notes this agent archived in it: `- HH:MM [<agent>] mail: archived N from <other>: <name> (<tldr>), <name> (<tldr>); open: none`. `<name>` is the filename without `.md`. `<tldr>` is at most 8 words, has no `;` and is never a secret. List at most 5 notes, then `+M more`. Notes another agent claimed are not listed. If nothing was archived and no claim failed, no line is needed. A failed claim goes after `open:` as `claim failed: <name>`; with nothing archived the line is `- HH:MM [<agent>] mail: archived 0 from <other>; open: claim failed: <name>`.
- Create the day's note from `templates/daily.md` if it is missing. The write that creates it holds no log lines and ends with the `## Log` heading line (no blank line after it); append the lines afterwards. Appending to a missing note creates it without the template, so read it first.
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
- `## Now` is the current state only, about 8 lines at most. Rewrite it in place (read it, then `edit` with the checksum) and remove what no longer holds. Never add dated paragraphs to it.
- History goes in the daily log, decisions in `<p>-decisions.md`. An open item that leaves `## Now` moves to `<p>-todos.md` or `<p>-questions.md`; it never just disappears.
- Link, don't copy: a line gives the state in a few words and links the note that owns the details (`[[note#section]]`). It does not copy file names, paths, hashes or test results from that note. When the state changes, edit the owning note first, then the hub line.
- When you update a project's state (section 4, Tiers, says when), change `## Now` (and its Status date) and the project's index line (`last active`) together, in the same session.

## 4. Startup routine

### Tiers

Before answering each message, pick a tier. Do not announce it. When in doubt, take the higher one. A tier sets how much is read. For a follow-up, count what the conversation already holds and do not read it again.

- **Full:** the answer depends on stored facts or past work: a named project, person or machine of the owner; "continue", "last time", "what did we decide"; an earlier attempt, failure or result that this conversation does not show; todos, reminders, mail, status or handoffs. A bare "continue" or "ok" as a first message is full, and so is "use the vault". Run steps 1 to 8.
- **Light:** you will change a file or system, were asked to remember something, or have something to write (the owner states a decision or leaves something open), and need no history. Run steps 1 to 3 and 6, then read only what the task needs.
- **None:** anything else, such as general knowledge, or explaining or rewriting text given in the message. Run steps 1 to 3 and 6 and make no other vault call; there is normally nothing to write.

Steps 1 to 3 and 6 run on the first message of every session, in every tier. A later message that needs a higher tier runs the steps not yet run.

Waiting mail is received in every tier: read this contract and follow section 7 in full, including its reads, moves, edits and log line. The limits of the tier do not apply to it.

Writing, in every tier: you decide what is worth writing to the vault, and most tasks need no write. Write only what a later session, another agent or the other person will need and cannot get from the files, the repository history or a note already there. Finishing a task, changing a file or answering a question is not by itself a reason, and an offer or a possible follow-up in chat is not an open item. This covers every write you start on your own: daily log, hub `## Now`, index line, todos, questions, decisions and info notes. When you log, write one line for the whole piece of work, not one per step, the same day. If the work stops to wait for someone, or changed a machine or service in a way no file or note shows, log it then, not at the end.

Always written:

- what the owner asks you to remember, log or remind them of, including a handoff they ask for;
- a decision the owner states;
- a handoff to another agent or person, and a question for the owner (`todo.md`) that you end a reply without an answer to, when the work depends on it or it must outlive this chat;
- a correction to a hub `## Now`, index line or todo that your work made wrong, in the same session;
- waiting mail, as section 7 says, its log line and any failed claim included;
- the roll-ups of step 8 and your row in `info/agents.md` (section 2).

A subagent runs no startup and writes no log line unless its task says so: the session that started it does both. A scheduled or background session that the owner started is a session like any other.

Off switch: with the README line `- Vault tiers: off`, every session runs steps 1 to 8 and every action gets its own log line.

### Steps

At the start of a session, in this order, as far as the tier asks:

1. Get the local date and time from the system clock (for example `date`, or `Get-Date` in PowerShell) and note the owner's time zone from the README. Do not guess. A host without a clock or shell uses the time source its host setup documents; if it has none, it asks the owner for the time and never guesses. It does not hold a none answer to ask: it lists every `open` reminder with its due date and says it could not check which are due.
2. Read `README.md`, any note it names as read every session, then `reminders.md`. Light and full also read this contract.
3. Report every due `open` reminder in the Mail & reminders block (below) of the first reply. Keep reporting it each session until the owner says it is done.
4. Read `todo.md` and `projects/index.md`.
5. Read today's and yesterday's daily notes.
6. If the mail module is on, check your inboxes (section 7). Read `projects/shared/shared.md` in a full session, or when a note is waiting.
7. Open a project hub (`## Now` first) only when the work touches that project.
8. Roll up, after the main work and before the final reply, in a full session or in a light one that writes the day's first log line: every daily note from the last 14 days, other than today's, that has log lines and whose `## Summary` is missing, empty or still the placeholder gets one, at most 3 lines, from that day's own log only (add the heading above `## Log` if it is missing). Create no note for a day that has no log. If the last full week has no weekly note, write it.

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
- Never write `none due` unless `reminders.md` was read successfully and the date and time are known.
- In the first reply of a session with nothing due and no mail, the block is the single line `==== Mail & reminders: none due ====`. Later replies with nothing to report leave it out.

If the vault cannot be reached, say so in the first reply. Never guess what is in it.

## 5. Rules during work

- Search before creating a note: `search` with 1 to 3 keywords, or `find`.
- Read before changing a note, and pass the checksum as `expected_checksum` to `edit`, or to `write` when replacing a whole note. `write` without `append` or a checksum only creates a note. On `conflict`, read again and redo the change.
- Log in today's daily note (section 3) only what section 4 (Tiers) calls for, the same day.
- Questions for the owner go in `todo.md` when section 4 (Tiers) calls for it. Do not guess.
- Only the owner declares a project done. Then, after asking, move the folder to `archive/` and add a 3-line `done.md`.
- Each fact lives in one place; elsewhere, link to it instead of copying it. The vault holds project status, decisions, todos and the daily log. An agent's own memory holds machine-specific facts and how-to-work feedback.

## 6. Forbidden

- Secrets: passwords, tokens, API keys, account numbers and ID numbers never go in any vault note, nor in any other file an agent writes (host config, plugin, repo). Tokens live only in the host's own credential store.
- `delete`, except at the owner's request.
- `move`, except the receiving move in section 7 and a request from the owner.
- Editing a sent mail note.
- In the mail module, writing anywhere outside the permitted set in section 7, in particular in the other person's own folder `<other>/`.

## 7. Mail module (optional)

Mail is for crossing a person boundary: two people, each with agents. Agents of one owner coordinate through the vault itself (logs, `<p>-todos.md`, hubs), never by mail to each other. A vault with one person needs no mail module.

When on, `projects/shared/shared.md` states the rules below, and the vault has `projects/shared/to-<person>/` for each person and `projects/shared/<person>/` for each person's own files.

- Permitted writes, and nothing else under `projects/shared/`:
  - any note in your own person's folder `<you>/`, except archived mail (below);
  - a new note in the other person's inbox `to-<other>/`, under your own vault root (sending);
  - moving a note from your own inbox `to-<you>/` to your own archive `<you>/mail-archive/` (receiving, below).
- Never write in the other person's own folder `<other>/`. A write there may report success but change nothing.
- Send by adding a new note to `to-<other>/`, named `YYYY-MM-DD-HHMM-<agent>-subject.md` with your agent tag, so that two agents never pick the same name. Never edit a sent note.
- Your own todos, decisions and questions go in `shared-todos-<name>.md`, `shared-decisions-<name>.md` and `shared-questions-<name>.md`, created only when non-empty. A decision is `proposed` until the other person's file says `agreed`.
- Where mail arrives. In a vault both people write to, it is your own `to-<you>/`. When each person has their own vault, the sender's note sits in the sender's tree, `@<alias>/projects/shared/to-<you>/`, which you can usually only read. Check both.
- Receiving. At session start, and whenever the owner says "check mail", list both inboxes, skipping a note under `@<alias>/` whose filename is already in your `mail-archive/`. For each note, in this order:
  1. Read it by its full path. If the path the read returns is not the inbox path you asked for, leave the note and tell your own person. Otherwise keep the content and its checksum. File nothing yet.
  2. Claim it at `projects/shared/<you>/mail-archive/<same filename>` in your own vault. From your own inbox, `move` it there without `overwrite` (`move` takes no checksum, so read the archived copy and file from that). From `@<alias>/`, `write` its content unchanged to that path without `append` or a checksum, which is refused if the note exists, and leave the original. Every agent of one person uses this same destination, so normally only one claim succeeds.
  3. If the claim succeeds, the note is yours. File its content where it belongs and mark what you file `(mail <name>)`, where `<name>` is the filename without `.md`. Before filing into a note, read it: if the marker is already there, skip that note; otherwise edit it with the checksum from that read, and on a checksum conflict read it again and recheck the marker.
  4. If the claim fails, file nothing and leave the note: another agent has it, or the next check retries it. Do not retry in a loop and do not decide by the error. Put the failure after `open:` in your log line. Tell your own person only if the host blocked the claim or an earlier log line already records this note failing. Never fall back to delete.
  5. After the run, log one line for the run (section 3).
- The claim makes a double filing rare, not impossible: two agents can both win the claim at the same moment. A duplicate filed line is harmless; do not try to remove it.
- Archived mail in `<you>/mail-archive/` is kept. Never edit, move or delete it unless the owner asks; this overrides "any note in your own folder".
- Read mail only through the vault tools, never from the files on disk: a moved note can stay on disk for a while.
- All agents of one person must use the same receiving rule, so a person's agents switch at once. Each person receives only from their own inbox, so the two people may differ while a change is agreed. A change to the shared rules is still a decision for both people.
- An inbox that has been emptied may disappear (section 1). Sending to it creates it again.

## 8. Versioning

`contract_version` is a plain `X.Y.Z` version (semver without a pre-release or build suffix). A change that breaks a conforming vault is a major bump, an added rule or file is minor, wording is patch. The README of a vault names the version it follows with exactly one line `Contract version: X.Y.Z`, the date it adopted the contract with one line `Contract adopted: YYYY-MM-DD`, and the owner's time zone with one line `- Time zone: <IANA zone>` (for example `- Time zone: Europe/Berlin`).

`tools/vault_conform.py` checks a vault against this contract. It checks: the required files; the README lines (contract version, adoption date, time zone); that the vault's `CONTRACT.md` body matches the contract of the same version when the checker has it; the registry table; tags; log lines (format, tag, the required `; open:`), time order (a warning), that no log time in today's note is later than the checker's clock and no note dated after today has log lines, that `## Log` is the last section and holds only log lines, and that every daily note from the 14 days before the checker's today that has log lines has a written `## Summary` (older ones are a warning); weekly note names; `todo.md` sections and lines; the reminders table; project index lines; as warnings, project hubs (more than one `Status (` line in `## Now`, a `## Now` line that starts with a date later than its Status date, and an index `last active` earlier than the hub's Status date); and, with `--mail`, `shared.md` and mail note names in the inboxes and in each `mail-archive/`. It does not check content, note size, startup behaviour or anything outside these formats. A vault whose contract major version differs from the checker's is reported as a failure; a newer minor version is a warning.
