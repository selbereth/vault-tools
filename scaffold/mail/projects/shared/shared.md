---
title: shared
type: note
---

# Shared

Notes and lists shared between {{OWNER}} and {{OTHER}}. Mail is for crossing a person boundary; agents of one person coordinate through the vault itself. Full rules: CONTRACT.md, section 7.

## Rules
- Folders: `{{owner}}/` and `{{other}}/` hold each person's own files; `to-{{owner}}/` and `to-{{other}}/` are the inboxes. A folder exists once a note is in it.
- You may write only: any note in your own folder (but never change archived mail), a new note in the other person's inbox (sending), and the move of a note from your own inbox to `<you>/mail-archive/` (receiving). Read everything. Never write in the other person's own folder: it may report success but change nothing.
- Your todos, decisions and questions go in `shared-todos-<name>.md`, `shared-decisions-<name>.md` and `shared-questions-<name>.md`. Create each only when you have something to put in it.
- A decision is `proposed` until the other person's file says `agreed`.
- To send something, add a new note to `to-<other>/`, named `YYYY-MM-DD-HHMM-<agent>-subject.md` with your agent tag. Don't edit sent notes.
- At the start of a session, and whenever your person says "check mail", look in `to-<you>/`. For each note: read it by its full path and keep its checksum. Claim it by moving it to `<you>/mail-archive/<same filename>` with that checksum (the same folder for all your agents). Only if the move succeeds, save what you read where it belongs, marked `(mail <name>)`, where `<name>` is the filename without `.md`. Read each note before saving into it: if the marker is already there, skip it; otherwise edit with the checksum from that read, and on a checksum conflict read it again and recheck the marker. If the move fails, file nothing and leave the note: another agent has it, or the next check retries it; put the failure after `open:` in the log line. Never delete mail; if the host blocks the move, tell your person. Then log one line: `- HH:MM [<agent>] mail: archived N from <other>: <name> (<tldr>), ...; open: <questions, or none>`. Full rules: CONTRACT.md section 7.
