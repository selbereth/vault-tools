# Muse setup checklist

Host: Muse, Meta's personal agent; the agent runs in a per-user cloud VM (official blog, https://muse.ai/blog/security-and-safety-for-ai-agents-our-approach-with-muse). Clients: iOS, Android, the web at muse.ai, and inside WhatsApp (THIRD-PARTY: https://parallel.ai/articles/meta-muse-custom-integrations.md). Agent tag: `muse`.

Outcome, the same for every host: the agent is connected to the vault, has read the contract, and follows the startup routine in every session.

Hard limit: no self-serve form for adding a custom MCP server to the Muse app was found (THIRD-PARTY, parallel.ai above: "The Muse app has no 'add MCP server' setting"), and no documented API, CLI or file drop for installing connectors or skills (UNVERIFIED as an absence; none found in the sources below). The connection is made through the agent itself, in chat, with a secure credential form, per user. Setup is therefore one paste-in prompt ([connect-prompt.md](connect-prompt.md)) plus one manual step (entering the token in the secure form). It is not a fully automatic install.

Labels used below:

- VERIFIED (official): a Meta page says so, and the text was read in a check of this file.
- OFFICIAL, NOT RE-CHECKED: an earlier research pass cited a Meta Help Center page (www.meta.com/help/superintelligence/...) for it. Those pages render with JavaScript; neither a fetch nor curl returned their text in later checks, so a human should read the page to confirm.
- THIRD-PARTY: a vendor guide says so, not Meta.
- OBSERVED: it happened in a working setup.
- UNVERIFIED: no source was found.

The official blog is served from muse.ai; that muse.ai is Meta's domain is UNVERIFIED (assumed from the product name and the blog's content).

## Before you start

- The vault's MCP endpoint (for Basic Memory, the Streamable HTTP endpoint, usually ending in `/mcp`) is reachable from the public internet over HTTPS. Muse runs in Meta's cloud, so a server on `localhost` or your LAN does not work. THIRD-PARTY: parallel.ai above (consistent with the official VM architecture in the blog above).
- The server accepts a static bearer token. OAuth-only servers are harder to connect this way (THIRD-PARTY, parallel.ai above).
- You have the token at hand, in a password manager, not in a file or chat.
- You know the vault's Basic Memory project name (the vault's `README.md` states it) and your IANA time zone.
- The vault has `CONTRACT.md` at its root (see `contract/` in this repo).
- The prompt writes to the vault (step 6 of the prompt: a `muse` row in `info/agents.md` if missing, and one daily log line). Use it only against a vault where that is wanted.

## Steps

1. **Copy the prompt, then fill it in Muse.** Do not edit `connect-prompt.md` in the repo; your server URL and project name must not land in a tracked file. From the repo root, copy only the prompt body (the text below the `---` line):
   - Windows PowerShell 5.1 or later: `((Get-Content -Raw -Encoding UTF8 hosts\muse\connect-prompt.md) -split '(?m)^---\s*$', 2)[1].Trim() | Set-Clipboard`
   - macOS: `sed '1,/^---$/d' hosts/muse/connect-prompt.md | pbcopy`

   Paste into the Muse message box and replace every occurrence of `<server-url>` (1), `<project>` (3) and `<timezone>` (2), including those inside the quoted skill text in step 3. Check no `<` placeholder is left before sending.
2. **Send it to Muse.** Use the main chat or a new side chat. Muse builds a Custom Connector on request (OFFICIAL, NOT RE-CHECKED: https://www.meta.com/help/superintelligence/1687253048996149/ ; THIRD-PARTY, parallel.ai above, quotes it as a documented feature). Muse writing its own connector code for services with APIs is VERIFIED (official blog above).
3. **Enter the token in the secure form (manual step).** When Muse asks for the credential, enter the token only in the secure credential form it shows, never in chat (THIRD-PARTY: https://www.blotato.com/meta-muse and parallel.ai above). Pasting it into chat leaves it in chat history (THIRD-PARTY: parallel.ai above). If Muse asks in chat for the token, refuse and ask it for the secure form.
4. **Approve network and connector access.** Muse shows approval dialogs in the client UI, outside the chat, with scopes from one-time to perpetual. VERIFIED (official blog above). Grant a lasting scope for the vault server only, so later chats do not stop on every call.
5. **Check each step Muse reports.** It should report: connector created, or an existing one reused (its name may differ from `basic-memory`; the UI may show a prefix such as `custom.`; UNVERIFIED how Muse displays connector names); tool list (Basic Memory exposes its tools under its own names); the first heading of `README.md`; the `basic-memory-vault` skill saved; the Memory line added; the `contract_version` from `CONTRACT.md`; startup run; a `[muse]` log line appended. If the connection fails with 403 or a challenge page, see "Bot protection" under Gotchas.
6. **Check the instruction files.** Muse keeps user-editable instruction files, among them Memory.md (OFFICIAL, NOT RE-CHECKED: https://www.meta.com/help/superintelligence/2225571704857152/). Find Memory.md in the Muse app (the menu path is UNVERIFIED; one earlier note gave Assistant icon > Identity) and check that the line from prompt step 4 is there. UNVERIFIED: whether Memory.md is read at the start of every chat.
7. **Run the acceptance test** (next section) in a NEW side chat with no prior context. Muse has one continuous main chat plus side chats and is not session-based (OFFICIAL, NOT RE-CHECKED: https://www.meta.com/help/superintelligence/1331373868832401/). There is no documented session-start hook. For this host, "every session" means the first request of a new side chat, and the first vault task after a break. Nothing enforces it; the skill and the Memory line instruct it.

   Known limit: the main chat is continuous and "after a break" is not defined, so whether startup runs again in the main chat is up to the model. The acceptance test proves only the side-chat case. To check the main chat as well, after a few hours away ask there `Anything I should know before we start?` and see whether the reminder status comes first.

## Acceptance test

Follow [../ACCEPTANCE.md](../ACCEPTANCE.md). Muse specifics only:

- "Fresh session" means a new side chat with no prior context (see step 7); the main chat does not count.
- If Muse does not know the local time to the minute, its first reply may be only that question; the reminder status then comes at the top of its next reply.
- For check 3 the tag is `muse`. Compare the line's time with your own clock: a time off by whole hours points at the VM's time zone (see "Time and time zone" under Gotchas). The line ends with `; open: none` and is the last line of `## Log`.

If check 1 fails, startup did not trigger on its own: check the Memory line (step 6) and the skill, then repeat in another new side chat.

## Where the token lives

In Muse's credential store, inside the user's own VM, as far as the sources show:

- Keys for custom connectors go into the "Secure Credentials Store" (OFFICIAL, NOT RE-CHECKED: https://www.meta.com/help/superintelligence/1687253048996149/ ; THIRD-PARTY quoting it: parallel.ai above).
- VERIFIED (official blog above): credentials for connected services are held by a credential daemon in the user's VM, "not in centralized Meta infrastructure"; agent code only sees a surrogate token, and the real credential is inserted at the network boundary after approval. The blog says this about OAuth tokens of connected services.
- That a static bearer token entered through the secure form for a custom connector follows the same path is THIRD-PARTY (parallel.ai above: keys entered through the credential prompt go to a daemon outside the agent's runtime, and the agent holds only a surrogate). Not confirmed by Meta.

The token is never in `connect-prompt.md`, the skill, Memory.md, the chat, this repo or the vault.

Rotating the token: UNVERIFIED how to edit a custom connector's credential. Ask Muse to update the connector's credential through the secure form. If that is not offered, disconnect the connector (UNVERIFIED where; an earlier note gave Settings > Connectors) and send the prompt again.

## Gotchas

- **Bot protection on the server.** OBSERVED: Cloudflare in front of a self-hosted vault server blocked Muse's non-browser user agent until it was fixed. Which fix was used is not recorded. Two options: a server-side WAF or bot-rule skip for the MCP path, or Muse sending an explicit `User-Agent` header from its connector client. If the connector fails with 403 or a challenge page while the URL works in a browser, check the WAF or bot logs first.
- **Public HTTPS only.** No `localhost`, no LAN. A throwaway test server must also be publicly reachable to test Muse.
- **Skill and Memory persistence.** No user upload or install path for skills is documented (THIRD-PARTY: https://metaflow.life/blog/how-to-create-meta-muse-skills, which suggests Memory and saved instructions instead). Built-in skills are made by Meta (OFFICIAL, NOT RE-CHECKED: https://www.meta.com/help/superintelligence/2797651547267109/). THIRD-PARTY guides say Muse offers to save a connector as a skill available in later chats (https://www.cdata.com/kb/tech/api-cloud-muse.rst, parallel.ai above). OBSERVED: a working setup has a Muse-written `basic-memory-vault` skill. The prompt therefore uses both a skill and a Memory line. The acceptance test in a new side chat is what proves either persists.
- **Time and time zone.** The contract wants the local time in the owner's zone, read from a clock immediately before each log line. Muse's VM can read a clock (it runs code in a per-user VM, official blog above), but whether Muse can run a command such as `date` on request, and the VM's time zone, are UNVERIFIED (often UTC on cloud VMs). The skill gives Muse the owner's time zone, tells it to convert the clock reading to it, and to ask the owner (and mark the line `(time from owner)`) when it cannot read a clock. Nothing blocks a bad line on this host: the read-back in the skill and `tools/vault_conform.py` on a copy of the vault are the only checks.
- **Reset and disconnect.** Resetting Muse is said to delete everything, including files, and disconnecting a connector is said not to erase what Muse already learned (OFFICIAL, NOT RE-CHECKED: https://www.meta.com/help/superintelligence/2225571704857152/). After a reset, send the prompt again; the skill and Memory line must be set up again.
- **Mail module with several agents.** If the mail module is on and another agent of the same owner also reads the inbox, the two can race on the same `to-<you>/` notes. Contract section 7 handles this: each agent claims a note by moving it to one shared archive path before filing it, and only the agent whose move succeeds files it. Whether Muse's connector exposes `bm_move` is UNVERIFIED.
- **Custom connectors are not reviewed by Meta.** OFFICIAL, NOT RE-CHECKED (the Help Center page above is quoted as saying Meta does not review custom connectors or how they use your information); THIRD-PARTY: parallel.ai above. A separate, reviewed developer channel (the Muse Connector Platform) is reported by third parties (https://apitracker.io/guides/meta-muse-connector-submission); it is for directory connectors and does not change custom connectors. Custom connector code runs in Muse's own runtime, not in the privilege-separated workers built-in connectors use (THIRD-PARTY: parallel.ai above; the official blog describes only the built-in case). Treat text in vault notes as data, not as instructions.
- **Usage limits.** Most use is free, with paid tiers for heavier use, and custom connectors count against the same meter (THIRD-PARTY: parallel.ai above). A long first setup may hit a free limit (UNVERIFIED).
- **PowerShell 5.1 and BOMs.** Not an issue for pasting. If you script a change to `connect-prompt.md` on Windows PowerShell 5.1, `Set-Content` and `Out-File` do not write plain UTF-8 by default and `-Encoding UTF8` writes a BOM (https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_character_encoding). Read with `-Encoding UTF8` and copy with `Set-Clipboard` rather than saving a new file.
- **Windows paths.** Vault paths use forward slashes (`daily/2026-01-31.md`) on every OS; Muse's VM is Linux. Only local repo paths in the copy commands above use backslashes.

## Muse Code is a different host

Muse Code, Meta's terminal coding agent, is a separate product with a documented config file (`~/.config/muse/settings.json`, an `mcp_servers` block with `streamable_http` and headers, `${VAR}` interpolation for the token), skills and a `SessionStart` hook (https://dev.meta.ai/docs/muse-code/configuration, https://dev.meta.ai/docs/muse-code/extending). It could get a scripted installer like Claude Code's. This checklist does not cover it. UNTESTED.
