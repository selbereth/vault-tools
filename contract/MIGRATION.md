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

1. Add `CONTRACT.md` at the vault root, its body copied unchanged from `contract/CONTRACT.md` of the version you adopt. Basic Memory may add frontmatter fields such as `permalink`; that is fine.
2. Add `info/agents.md` with the registry table from the scaffold (`scaffold/core/info/agents.md`). Seed it with one row per agent tag already used in the vault's logs and `todo.md`, with the date the row is added. The tags in use are what the checker's "tag required" and "not in info/agents.md" findings point at.
3. Add to `README.md`, near the top:

```
Contract version: X.Y.Z
Contract adopted: YYYY-MM-DD
```

   `Contract adopted` is the day the contract is added. Daily notes dated before it are legacy: the checker reports their old formats as warnings and does not fail on them.

4. Add to `README.md` the vault facts the contract asks for, if they are not already there: `- Basic Memory project name: <name>`, `- Mail module: on` or `off`, and `- Time zone: <IANA zone>` (the owner's zone; log times are local wall-clock time in it).
5. Only if the checker reports them, and only with the owner's yes: add the missing structure to files that are edited in place rather than appended to, such as the `## Open` and `## Done` headings in `todo.md`, the `Due | Reminder | Topic | Status` table in `reminders.md`, or the line format in `projects/index.md`. Move existing lines under the new headings without changing their text.
6. Optional, only after the owner approves: shrink `README.md` to a pointer to `CONTRACT.md` plus the owner-specific parts (owner, contract version and adoption date, project name, mail module, time zone, local additions). Rules that now live in the contract are removed from the README; rules that are local to this vault stay under `## Local additions`.

## After

- Run the checker again on a fresh copy. Exit 0 with only `warning:` lines for legacy notes and out-of-order times is the expected result.
- Agents start following the contract's startup routine. Host setup is separate from this plan.
- If the vault has the mail module and its agents still delete filed mail, switching to the archive rule (section 7) changes `shared.md`, which both people share: it is a decision, `proposed` until the other person agrees, and then each person's agents switch together; the two people may switch at different times (section 7).
- If the vault has the mail module, check that the existing `projects/shared/` folder names are lowercase and match the contract. Renaming folders moves notes, so it needs the owner's yes and the other person's agreement.
