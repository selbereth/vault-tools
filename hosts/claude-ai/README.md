# claude.ai host

Connects Claude on claude.ai (web, desktop and mobile apps on the same account) to a Basic Memory vault that follows `contract/CONTRACT.md`. Agent tag: `claude-chat`.

claude.ai has no hooks and no install script. Its closest thing to an installer is:

- a custom connector added in claude.ai settings, which holds the server URL and token;
- [project-instructions.md](project-instructions.md), pasted into a project's instructions, which points Claude at `CONTRACT.md` in the vault and tells it to run the startup routine at the start of every chat.

The rules stay in the vault. The pasted text only points Claude to them and repeats the few rules a chat agent must not miss. Nothing enforces it: startup runs only because the model follows the instructions, and only in chats inside that project. The acceptance test checks one chat, not every future chat.

The Claude Desktop app is an entry point into Claude Chat and Claude Code, not a separate host: Desktop chats log as `[claude-chat]` with the same claude.ai connector and Project instructions (the connector-in-Desktop part is partly verified), and Claude Code sessions started from Desktop follow `../claude-code/`. There is no `claude-desktop` tag.

Follow [CHECKLIST.md](CHECKLIST.md) step by step. It ends with the shared acceptance test in [../ACCEPTANCE.md](../ACCEPTANCE.md), plus the claude.ai specifics.

Files:

- `CHECKLIST.md`: setup steps, acceptance test, where the token lives, gotchas, sources.
- `project-instructions.md`: the paste-in text, with two placeholders (`<connector>`, `<project>`) and no URL or token.
