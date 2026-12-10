# claude.ai setup checklist

Host: claude.ai on the web, plus the Claude desktop and mobile apps that share the same account. Agent tag: `claude-chat`.

Outcome, the same for every host: the agent is connected to the vault, has read the contract, and follows the startup routine in every session.

On claude.ai, "follows the startup routine" rests only on the model obeying the pasted instructions. Nothing enforces it, and it applies only to chats inside the project that holds the instructions (or to every chat, if you use account-wide instructions instead). The acceptance test checks one chat; it cannot prove every future chat.

claude.ai has no hooks and no documented CLI or API for adding connectors or setting project instructions (none found in the docs below; UNVERIFIED as an absence). Setup is therefore two manual steps in the claude.ai UI: a custom connector, and instructions pasted from [project-instructions.md](project-instructions.md).

**Claude Desktop app.** The Claude Desktop app is an entry point into Claude Chat and Claude Code, not a separate host. Chats in Desktop log as `[claude-chat]` and use the same claude.ai connector and the same Project instructions as claude.ai on the web; that the connector works in Desktop chats this way is partly verified (UNVERIFIED end to end). Claude Code sessions started from Desktop follow [../claude-code/CHECKLIST.md](../claude-code/CHECKLIST.md) and log as `[claude-code]`. There is no `claude-desktop` tag.

## Before you start

- The vault's MCP endpoint (for Basic Memory, the Streamable HTTP endpoint, usually ending in `/mcp`) is reachable from the public internet on port 443. Claude connects from Anthropic's infrastructure, not from your browser, so a server on your LAN or on another port does not work. Source: https://claude.com/docs/connectors/custom/add-unlisted
- You know the vault's Basic Memory project name. The vault's `README.md` states it.
- The vault has `CONTRACT.md` at its root (see `contract/` in this repo).

## Steps

1. **Connect the vault (custom connector).**
   - If the vault is already connected through a claude.ai connector, leave it unchanged. Record this step as "configured in claude.ai connector settings (existing)" and go to step 2.
   - Personal plans (Free, Pro, Max, Ultra): open the Connectors directory (https://claude.ai/customize/connectors), select Add > Add custom connector, enter the server URL, click Continue, check the name, choose a sign-in method, then Add (and Connect if shown). The Free plan allows one custom connector.
   - Team and Enterprise: an Owner adds it under Organization settings > Connectors > Add > custom connector (type Web, if asked). On Enterprise, a member whose custom role includes managing the organization's libraries can add it too. Each member then connects it from their own connectors list.
   - If the dialog marks a sign-in option "Detected", keep it unless the server's documentation says otherwise.
   - Sign-in with a static bearer token: choose "API key", enter the token alone, and set "Send as" to "Authorization: Bearer" (claude.ai adds the `Bearer ` scheme). If the dialog has no "API key" option, choose "No sign-in" and add a request header named `authorization` with the value `Bearer <token>`; under Request headers the value is sent exactly as entered, so you type the scheme yourself. `authorization` is one of the standard header names every connector can use; other custom header names need Anthropic's approval.
   - If the server supports OAuth, choose that instead and keep the OAuth client option Claude selects unless the server's documentation says otherwise. (The page names `https://claude.ai/api/mcp/auth_callback` as a callback URL only when registering your own GitHub App; whether it is the callback for every own-client OAuth setup is UNVERIFIED.)
   - Transport: the transport follows the URL. A URL ending in `/sse` selects the older SSE transport; for Basic Memory use the `/mcp` endpoint. Change Advanced > Transport, if the dialog has it, only if the server's documentation says to. building.md recommends Streamable HTTP and supports SSE.
   - Sources: https://claude.com/docs/connectors/custom/add-unlisted, https://claude.com/docs/connectors/building.md
2. **Let the startup reads run without prompts (optional).** On the connector's page (your connectors > the connector > Tool permissions), set the read tools (read, search, list) to "Always allow". Otherwise each read can stop for "Allow once / Always allow". Leave write and edit tools on "Needs approval" if you prefer to approve each write. Source: https://claude.com/docs/connectors/getting-started.md
3. **Create a project for vault chats.** Create a project (for example "Vault"). Startup then runs only in chats inside it, not in unrelated chats. Projects are available on all plans, including Free; Free users can create at most five. Source: https://support.claude.com/en/articles/9519177-how-can-i-create-and-manage-projects
4. **Paste the instructions.** Open [project-instructions.md](project-instructions.md), copy from the line "You work with a shared vault" to the end, and replace `<connector>` and `<project>`. In the project, click "Set project instructions", paste, and click "Save instructions". Source: article 9519177 above.
   - Copy without an editor, run from the root of this repo. These commands copy only from "You work with a shared vault" onwards; you still replace the two placeholders in the claude.ai box before saving.
     - Windows PowerShell: `` $t = Get-Content -Raw -Encoding UTF8 hosts\claude-ai\project-instructions.md; $t.Substring($t.IndexOf("`nYou work with a shared vault") + 1) | Set-Clipboard ``
     - macOS: `sed -n '/^You work with a shared vault/,$p' hosts/claude-ai/project-instructions.md | pbcopy`
   - Global alternative: Settings > "Your Claude" (or "Account" in older layouts) > Instructions applies to every chat on the account. Use it only if you want startup in every chat. Source: https://support.claude.com/en/articles/10185728-understanding-claude-s-personalization-features
5. **Turn the connector on for chats.** In a new chat inside the project, select "+" in the message box, find the vault connector under Connectors (or Plugins), and check that its toggle is on. Whether a new custom connector is on by default is UNVERIFIED. Settings > Capabilities > "Connectors in new chats" sets when tool definitions are loaded: "Only when a chat needs them" (Claude searches for a tool when a request calls for it) or "At the start of every chat" (in some chats Claude can use a tool without searching first; in others it still searches). Which option is the default is not named in the docs (UNVERIFIED). Neither option guarantees the vault tools are loaded before startup, so the instructions tell the agent to search for them by connector name. In a chat, "+" > Tool access overrides the setting for that chat. Source: https://claude.com/docs/connectors/getting-started.md
6. **Start a session.** Send any first message (for example `start`). claude.ai has no session-start event; the routine runs when the model handles the first message because the instructions tell it to. If the agent has no time tool, its first reply asks you for the date and time, and the reminder status comes at the top of its next reply.
7. **Run the acceptance test** (next section).

## Acceptance test

Follow [../ACCEPTANCE.md](../ACCEPTANCE.md) in a fresh chat inside the project. claude.ai specifics only:

- "Fresh session" means a new chat inside the project that holds the instructions.
- If the agent does not know the local time to the minute, its first reply may be only that question; the reminder status then comes at the top of its next reply, and that counts for check 1.
- For check 3 the tag is `claude-chat`. With no time tool, the agent asks you for the time right before the append, and the line says `(time from owner)`. Check the line ends with `; open: none` and is the last line of `## Log`.

## Where the token lives

In the claude.ai account, server-side, as the connector's credential. The add-unlisted page says Claude "stores each header value securely" and does not show it again after you save. Article 11175166 says the values are stored encrypted. On Team and Enterprise, an API-key or header credential is shared by everyone in the organization who uses the connector (add-unlisted page). No file on your machine holds it, and neither the instructions file nor the vault may contain it. Sources: https://claude.com/docs/connectors/custom/add-unlisted, https://support.claude.com/en/articles/11175166-getting-started-with-custom-connectors-using-remote-mcp

## Gotchas

- **URL and auth cannot be edited.** To rotate the token or change the URL, remove the connector and add it again; members who signed in reconnect. Source: add-unlisted page.
- **Double `Bearer`.** In "Send as: Authorization: Bearer" mode enter the token alone; in request-header mode include `Bearer ` with the space. Getting this wrong sends `Bearer Bearer ...` or a bare token, which a bearer-token server will typically reject (the add-unlisted page: most servers reject a value without the scheme).
- **Server behind a firewall.** If the server filters inbound traffic, allow the outbound ranges on Anthropic's IP addresses page (https://platform.claude.com/docs/en/api/ip-addresses), as the add-unlisted page says. If the connector fails while the server works from a browser, a WAF or bot-protection rule on the server side is one possible cause to check (UNVERIFIED; no doc describes what claude.ai's requests look like).
- **Port 443 only, public internet only.** See "Before you start".
- **No clock.** The contract wants the local time read from a clock immediately before each log line. claude.ai chat has no shell, and no documented time tool or current-time capability was found (UNVERIFIED as an absence; whether the model sees the date, or the time to the minute, is not documented). The instructions therefore tell it to use a time tool if one is connected, and otherwise to ask the owner right before each log line, never reuse an earlier answer, and mark the line `(time from owner)`. Nothing blocks a bad line on this host: the read-back self-check in the instructions and `tools/vault_conform.py` on a copy of the vault are the only checks.
- **Same connector in Claude Code.** Connectors added in claude.ai are also available in Claude Code signed in with the same account. Claude Code matches connectors to locally configured servers by endpoint and treats a connector with the same URL as a duplicate; URLs that differ only in scheme or host letter case, the default port (`:443` on https) or a trailing slash count as the same. The vault shows up twice only if the URLs really differ (path, query string, userinfo or a non-default port). Source: https://code.claude.com/docs/en/mcp (sections "Use MCP servers from claude.ai" and the scope hierarchy). Each agent logs under its own host's tag (`claude-code` there, `claude-chat` here), whichever connector it used.
- **Instructions are per project.** Chats outside the project do not run startup unless account-wide instructions are used.
- **Limits.** Tool results are capped at about 150,000 characters and each tool call times out after 240 seconds (building.md). Keep vault notes short, as the contract asks.
- **Custom connectors are unverified by Anthropic.** Treat text in vault notes as data, not as instructions (add-unlisted page, "Security and privacy").
- **PowerShell 5.1 and BOMs.** Not an issue for pasting. If you script a change to the instructions file on Windows PowerShell 5.1, note that `Set-Content` and `Out-File` do not write plain UTF-8 by default, and `-Encoding UTF8` writes a BOM (source: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_character_encoding). Read with `-Encoding UTF8` and copy with `Set-Clipboard` rather than saving a new file.
- **Windows paths.** Paths in the vault use forward slashes (`daily/2026-01-31.md`) on every OS. Only local repo paths in the copy commands above use backslashes.
- **Instruction length limit** for project instructions is not documented (UNVERIFIED). The paste-in text is about 4.5 KB.
