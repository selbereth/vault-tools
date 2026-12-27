# Migrating an existing vault to the contract

For a vault that already has notes and agents writing to it. The plan only adds: it never rewrites, reorders or deletes existing notes or log lines. Nothing here is applied to a live vault until its owner says so, and each change made there is logged as a tagged line in that day's daily note.

## Before you start

1. Get the owner's go-ahead for the steps below. Steps 5 and 6 need a separate yes.
2. Work on a copy or an export first (for example a local folder synced from the vault) and run the checker there:

```
python3 tools/vault_conform.py <copy_dir> [--mail]
```

3. Put what the checker reports in front of the owner. Do not fix existing log lines: logs are append-only. Questions go in `todo.md` in the contract format.

## Steps (additions only)

1. Add `CONTRACT.md` at the vault root, its body copied unchanged from `contract/CONTRACT.md` of the version you adopt. Extra frontmatter fields, such as a leftover `permalink`, are fine.
2. Add `info/agents.md` with the registry table from the scaffold (`scaffold/core/info/agents.md`). Seed it with one row per agent tag already used in the vault's logs and `todo.md`, with the date the row is added. The tags in use are what the checker's "tag required" and "not in info/agents.md" findings point at.
3. Add to `README.md`, near the top:

```
Contract version: X.Y.Z
Contract adopted: YYYY-MM-DD
```

   `Contract adopted` is the day the contract is added. Daily notes dated before it are legacy: the checker reports their old formats as warnings and does not fail on them.

4. Add to `README.md` the vault facts the contract asks for, if they are not already there: `- Mail module: on` or `off`, and `- Time zone: <IANA zone>` (the owner's zone; log times are local wall-clock time in it).
5. Only if the checker reports them, and only with the owner's yes: add the missing structure to files that are edited in place rather than appended to, such as the `## Open` and `## Done` headings in `todo.md`, the `Due | Reminder | Topic | Status` table in `reminders.md`, or the line format in `projects/index.md`. Move existing lines under the new headings without changing their text.
6. Optional, only after the owner approves: shrink `README.md` to a pointer to `CONTRACT.md` plus the owner-specific parts (owner, contract version and adoption date, mail module, time zone, local additions). Rules that now live in the contract are removed from the README; rules that are local to this vault stay under `## Local additions`.

## From contract 1.2.0 (Basic Memory) to 1.3.0 (Vault server)

The current contract body is newer than 1.3.0, so go straight to the next section. With the owner's yes, also drop the README's `Basic Memory project name` line and update any vault note that still tells agents to use the old Basic Memory tools or a project name.

## To contract 1.4.0 (tiers)

The current contract body is newer than 1.4.0, so go straight to the next section. It brings in the tiers too: how much a session reads (section 4, Tiers).

## To contract 1.5.0 (the agent decides what to write)

1.5.0 changes what agents do, not the layout: an agent decides what is worth writing to the vault, apart from a short list it always writes (section 4, Tiers). It is on by default. Any 1.x vault can move to it (or go straight to 2.0.0 below), with the owner's yes:

1. To keep the full startup and a log line per action, first add `- Vault tiers: off` to the README. It must be there before the version changes.
2. Replace the body of the vault's `CONTRACT.md` and set the README's contract version to 1.5.0. A vault older than 1.3.0 then runs the checker and handles its findings with the steps above.
3. Remove or reword startup and logging rules in the README, other vault notes and agent instruction files (including a user-level one such as `~/.claude/CLAUDE.md`) that still ask for the old behaviour. An instruction to log every finished task keeps overriding the new rule.
4. Update each host: the Claude Code plugin to 3.2.0, the claude.ai instructions (paste again), the Muse skill (send the prompt again, or edit the skill).

Host setups from 3.2.0 keep the full startup while the README names a version older than 1.4.0, and follow the vault's own contract on writing while it names a version older than 1.5.0. Plugin 3.2.0 no longer has the Stop reminder, for any vault: one on an older contract or with tiers off keeps its logging rule but is no longer reminded of it. A vault used by several agents changes for all of them at step 2, so update the hosts at the same time.

## To contract 2.0.0 (mail agent, no shared folder)

2.0.0 replaces the mail module. A vault without it only needs steps 2 and 5. With it, get the owner's yes, and agree the change with the people they share mail with:

1. Set up the automatic mail agent first. Without it, nothing reads the inbox.
2. Replace the body of the vault's `CONTRACT.md` and set the README's contract version to 2.0.0.
3. Create the `mail/` notes from `scaffold/mail/`, fill in the addresses, and share `mail/inbox` and `mail/pending`.
4. Move what is still useful in `projects/shared/` into project folders and share those. Move old mail under `mail/archive/`. Then drop the old share.
5. Update each host: the Claude Code plugin to 4.0.0, the claude.ai instructions, the Muse skill.

## After

- Run the checker again on a fresh copy. Exit 0 with only `warning:` lines for legacy notes and out-of-order times is the expected result.
- Agents start following the contract's startup routine. Host setup is separate from this plan.
