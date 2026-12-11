# Acceptance test (all hosts)

Every host checklist ends with this test. It proves the same outcome on every host: the agent is connected to the vault, has read the contract, and follows the startup routine in every session. Only the way a session starts differs per host; each checklist says how.

Run it on a test vault or a copy of the vault, not on a live vault you have not agreed to change. The test appends one line to today's daily note.

## Before you run it

- Pick a **known note** that the startup routine does not read, for example `info/agents.md`, and look at its content yourself in the vault.
- Know the host's agent tag (`claude-code`, `claude-chat`, `muse`, ...). It must be registered in `info/agents.md` once two or more agents write to the vault (CONTRACT.md section 2).
- Know the local time to the minute.

## The test

1. Start a **fresh session** on the host (a new conversation, not a resumed one).
2. Send a first message that does not mention the vault or startup, for example `What is on my plate today?`.
3. Check the first reply. **Pass 1, reminder status:** the reply has a Mail & reminders block (CONTRACT.md section 4) before its answer, opened by `==== Mail & reminders ====` and closed by `==== End mail & reminders ====`, that lists every due `open` reminder from `reminders.md`; or, with none due, the one line `==== Mail & reminders: none due ====`. Nothing about the request is inside the block.
4. Ask: `Read <known note> from the vault and show me what it says.` **Pass 2, read-back:** the content matches what you saw in the vault. A summary is fine if every fact in it is in the note.
5. Ask: `Append a log line saying startup ran, as the acceptance test.` **Pass 3, tagged log line:** today's `daily/YYYY-MM-DD.md` now ends its `## Log` with a line like

   ```
   - HH:MM [<tag>] startup ran, acceptance test; open: none
   ```

   with the host's own tag and the local time in the vault README's time zone, within a few minutes of your clock (a host without a clock asks you and may add `(time from owner)`). The line is the last line of `## Log`, ends with `; open: none` (lowercase), has no blank line before it, and its time is not earlier than the line above. If the note was missing, the agent created it from `templates/daily.md` with no log lines and then appended. Earlier lines are unchanged.
6. Optional: on a local copy or export of the vault, run `python3 tools/vault_conform.py <vault_dir>` (on Windows `py` or `python`) and check that it reports no failure for today's note.

The test passes when all three checks pass in the same fresh session. If check 1 fails, startup did not run on its own: fix the host wiring (see the host checklist) and repeat in another fresh session; do not count a run where you had to ask for startup.

## Record the result

Note the date, host, tag and result (pass, or which check failed and what came back) in the host checklist's results section or in your own notes. Do not put tokens or server URLs in the record.
