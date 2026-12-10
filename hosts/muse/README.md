# Muse host

Connects Muse, Meta's personal agent, to a Basic Memory vault that follows `contract/CONTRACT.md`. Agent tag: `muse`.

Muse has no install script, and no self-serve form for MCP servers was found (see CHECKLIST.md for sources and labels). Its closest thing to an installer is:

- [connect-prompt.md](connect-prompt.md), one prompt pasted into a Muse chat. It asks Muse to build a Custom Connector for the vault, save a short `basic-memory-vault` skill, add one line to its Memory, read `CONTRACT.md`, and run startup once;
- one manual step: entering the token in Muse's secure credential form, which keeps it in Muse's Secure Credentials Store.

The rules stay in the vault. The skill only says where the vault is, that `CONTRACT.md` is the rulebook, and when to run startup.

Follow [CHECKLIST.md](CHECKLIST.md) step by step. It ends with the shared acceptance test in [../ACCEPTANCE.md](../ACCEPTANCE.md), plus the Muse specifics.

Files:

- `CHECKLIST.md`: setup steps, acceptance test, where the token lives, gotchas, sources.
- `connect-prompt.md`: the paste-in prompt, with three placeholders (`<server-url>`, `<project>`, `<timezone>`) and no token. Do not edit it in the repo; fill the placeholders in the Muse message box.

Status: UNTESTED as written. A hand-built connection of the same shape (custom connector plus a Muse-written vault skill) worked in practice: it reported reminders, read notes and wrote tagged log lines. The acceptance test as now written has not been run against it. These files have not been run in Muse.
