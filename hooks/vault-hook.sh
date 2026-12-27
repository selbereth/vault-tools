#!/bin/sh
# Claude Code hooks for a vault that follows the vault contract.
# POSIX sh only: it runs under sh on macOS/Linux and under Git Bash on Windows.
#
#   session-start  SessionStart: print the tiers and startup list (becomes context); a short
#                  reminder after compaction, and a re-check list on resume or fork
#   pre-write      PreToolUse on the Vault server's write/edit: deny a daily-note write that breaks
#                  the log rules (CONTRACT.md section 3): not an append, a leading blank line, a bad
#                  line format, or a time more than 3 minutes from the local clock. Daily notes are
#                  daily/YYYY-MM-DD.md, with or without the user folder in front
#
# Opt-in: every mode does nothing until the plugin option vault_hooks is true (the 2.x option
# vault_project, when set, still counts), so installing or updating the plugin changes nothing
# on its own.
# Plugin options arrive as CLAUDE_PLUGIN_OPTION_<KEY>.
# VAULT_TOOLS_CHILD=1 marks a headless daily-log run (this plugin starts none). Only pre-write
# runs there, in a strict form: it denies every write/edit except an append to
# daily/<today>.md whose lines pass the checks. The other modes do nothing there.
# Test knob: VAULT_HOOK_NOW='YYYY-MM-DD HH:MM' replaces the clock.

mode=$1
input=$(cat)

child=${VAULT_TOOLS_CHILD:-}
# The headless daily-log run gets only the write guard, in its strict form.
[ -z "$child" ] || [ "$mode" = pre-write ] || exit 0
# Opt-in gate: without the option, SessionStart and the write guard do nothing (the guard
# still runs in the headless daily-log run).
enabled=
case ${CLAUDE_PLUGIN_OPTION_VAULT_HOOKS:-} in true|True|TRUE|1|yes|on) enabled=1 ;; esac
[ -z "${CLAUDE_PLUGIN_OPTION_VAULT_PROJECT:-}" ] || enabled=1
[ -n "$enabled" ] || [ -n "$child" ] || exit 0

# Value of a top-level JSON string field, with \\ unescaped (Windows paths). Good enough
# for the flat hook payloads; it is not a general JSON parser.
field() {
  printf '%s' "$input" | tr -d '\n' |
    sed -n "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" | sed 's/\\\\/\\/g'
}

# Value of a key anywhere in a JSON payload (first match), string escapes decoded (\uXXXX is
# left as is); non-string values (true, 3) as written. A small tokenizer, so text inside a
# string value never counts as a key. Used for the nested tool_input of PreToolUse.
json_get() {
  printf '%s' "$input" | LC_ALL=C awk -v want="$1" '
    function skipws(k) { while (k <= n && substr(s, k, 1) ~ /[ \t\r\n]/) k++; return k }
    function readstr(   out, c, e) {  # s[i] is the opening quote; leaves i after the closing one
      out = ""; i++
      while (i <= n) {
        c = substr(s, i, 1)
        if (c == "\\") {
          e = substr(s, i + 1, 1)
          if (e == "n") out = out "\n"; else if (e == "t") out = out "\t"
          else if (e == "r") out = out "\r"; else if (e == "u") out = out "\\u"
          else out = out e
          i += 2; continue
        }
        if (c == "\"") { i++; return out }
        out = out c; i++
      }
      return out
    }
    { s = s $0 "\n" }
    END {
      n = length(s); i = 1
      while (i <= n) {
        if (substr(s, i, 1) != "\"") { i++; continue }
        str = readstr(); j = skipws(i)
        if (substr(s, j, 1) != ":") continue
        i = skipws(j + 1)
        if (str != want) continue
        if (substr(s, i, 1) == "\"") { printf "%s", readstr(); exit }
        v = ""
        while (i <= n && substr(s, i, 1) !~ /[,}\] \t\r\n]/) { v = v substr(s, i, 1); i++ }
        printf "%s", v; exit
      }
    }'
}

tag=claude-code

# Local clock: date and time (VAULT_HOOK_NOW overrides both, for tests), zone and UTC offset.
now=${VAULT_HOOK_NOW:-$(date '+%Y-%m-%d %H:%M')}
today=${now% *}
hm=${now#* }
zone="$(date +%Z 2>/dev/null), UTC$(date +%z 2>/dev/null)"
yesterday=$(date -d "$today -1 day" +%Y-%m-%d 2>/dev/null ||
  date -j -v-1d -f %Y-%m-%d "$today" +%Y-%m-%d 2>/dev/null || printf 'the day before %s' "$today")

clock_line() {
  printf 'Local clock now: %s %s (this machine: %s). Daily notes (under the vault root): today daily/%s.md, yesterday daily/%s.md. The vault README'"'"'s Time zone line is the owner'"'"'s zone; if it differs from this machine'"'"'s, say so before writing log times.\n' \
    "$today" "$hm" "$zone" "$today" "$yesterday"
}

session_start() {
  source=$(field source)
  clock_line
  if [ "$source" = resume ] || [ "$source" = fork ]; then
    cat <<EOF
Vault (resumed session): time may have passed since this session last ran. Before answering, get the real time with \`date\`, re-read reminders.md in the vault (and, if the mail module is on, handle mail as CONTRACT.md section 7 says: from contract 2.0.0 that is only listing mail/action-items/, never the inbox), and report every due open reminder in the Mail & reminders block (CONTRACT.md section 4), or its one-line none-due form. Then pick the tier for the message (CONTRACT.md section 4): a full one also re-reads today's daily note (daily/YYYY-MM-DD.md) and, if the date changed, does the roll-ups. With a contract older than 1.4.0 or tiers off, always do both. Keep following CONTRACT.md; your agent tag is \`$tag\`. If the vault cannot be reached, say so.
EOF
    return
  fi
  if [ "$source" = compact ]; then
    cat <<EOF
Vault (after compaction): what startup already read in this session still counts. Keep following CONTRACT.md in the vault (agent tag \`$tag\`). Its tiers still apply: run only the steps a message needs that were not yet run. With contract 1.5.0 or later and tiers not off, you decide what is worth writing to the vault (CONTRACT.md section 4): most tasks need no write, but always write what I ask you to remember, log or remind me of, a decision I state, a handoff, a question for me that you end a reply without an answer to, when the work depends on it or it must outlive this chat, a correction to a note your work made wrong, an answer to a waiting mail question, and upkeep the contract requires (step 8 roll-ups, your agent registry row), which is not subject to this judgement. With an older contract, write as it says (re-read CONTRACT.md section 4 if you no longer have its wording); with tiers off, log every action. Log lines go at the end of today's daily note with the vault's write tool and \`append: true\`: \`- HH:MM [$tag] what you did; open: none\` (or the open questions), HH:MM read with \`date +%H:%M\` right before the write.
EOF
    return
  fi
  cat <<EOF
Vault startup (vault-tools plugin). The vault is a Vault server (MCP server \`vault\`: read, list, find, search, write, edit, move, backlinks, whoami; no project argument). Its rules are CONTRACT.md at the vault root, if there is one, and they win over anything here. Your agent tag is \`$tag\`; if info/agents.md has no row for it, add your row before your first log line (CONTRACT.md section 2). If the vault tools are deferred, load them with ToolSearch first.

Vault root: \`list\` with no folder; if README.md or todo.md is there, the root is empty, otherwise it is \`<user>/\` with the user from \`whoami\`. Every path below is under it.

Tiers: they apply when the README's \`Contract version:\` is 1.4.0 or later and it has no \`- Vault tiers: off\` line. Otherwise run steps 1 to 8 in every session and follow that vault's CONTRACT.md on logging. Pick a tier for each message before answering, without saying so; in doubt, take the higher one. A tier sets how much is read; for a follow-up, count what the conversation already holds and do not read it again:
- full: the answer depends on stored facts or past work (a named project, person or machine of mine; continue, last time, what did we decide; an earlier attempt, failure or result this conversation does not show; todos, reminders, mail, status, handoffs; a bare continue or ok as the first message; use the vault). Steps 1 to 8.
- light: you will change a file or system, were asked to remember something, or have something to write (I state a decision or leave something open), and need no history. Steps 1, 2, 3 and 6, then only what the task needs.
- none: anything else, with normally nothing to write. Steps 1, 2, 3 and 6, no other vault call.
Mail is handled in every tier, as CONTRACT.md section 7 says, its log line included; the limits of the tier do not apply to it. From contract 2.0.0 that means the waiting questions in mail/action-items/ only: another agent reads the inbox. When asked to check mail, also list the inbox, without reading it, and warn about unread mail (section 7).

Before answering the first message, in this order, as far as its tier asks (a later message that needs more runs the steps not yet run):
1. The local clock above is the time at session start. Before each log line, read it again with \`date +%H:%M\`. Do not guess it, round it or take it from tool output (often UTC).
2. Read README.md, any note it names as read every session, then reminders.md. Light and full also read CONTRACT.md (the rules) if it exists.
3. Report every due open reminder, and any waiting mail question, in the Mail & reminders block of your first reply (CONTRACT.md section 4; opened by \`==== Mail & reminders ====\` and closed by \`==== End mail & reminders ====\`, before your answer; with nothing due and nothing waiting, the one line \`==== Mail & reminders: none due ====\`, and never \`none due\` unless reminders.md was read and the date and time are known).
4. Read todo.md and projects/index.md.
5. Read today's and yesterday's daily notes (paths above).
6. If the README says the mail module is on, list mail/action-items/ and report each question; do not read the inbox. (A vault on a contract older than 2.0.0 instead follows its own CONTRACT.md section 7.)
7. Open a project hub only when the work touches that project.
8. Roll-ups as CONTRACT.md section 4 says, after the main work (also in a light session that writes the day's first log line): a missing ## Summary for any day in the last 14 days that has a log, and last week's weekly note.

Writing to the vault (CONTRACT.md section 4): with contract 1.5.0 or later and tiers not off, you decide what is worth writing, and most tasks need no write. Write only what a later session, another agent or the other person will need and cannot get from the files, git or the notes already there; a finished task, a changed file, an answered question or a follow-up you offered is no reason by itself. This covers the daily log, hubs, the index, todos and decisions. Always write: what I ask you to remember, log or remind me of; a decision I state; a handoff, or a question for me that you end a reply without an answer to, when the work depends on it or it must outlive this chat; a correction to a note your work made wrong; an answer to a waiting mail question; and upkeep the contract requires (step 8 roll-ups, your agent registry row), which is not subject to this judgement. When you log, one line per piece of work. If the work stops to wait for someone, or changed a machine or service in a way no file or note shows, log it then, not at the end. With a contract older than 1.5.0, write as that contract says; with tiers off, every action gets its own line.

Daily log (CONTRACT.md section 3): lines are appended at the end of ## Log with \`write\` and \`append: true\` (create a missing note from templates/daily.md first), content exactly \`- HH:MM [$tag] what you did; open: none\` (or the open questions), no leading blank line. HH:MM is the local time when you write the line. A PreToolUse hook of this plugin denies daily-note writes that break this; after a write, read the end of the note back and check the line.

If the vault cannot be reached, say so in your first reply. Never guess what is in it.
EOF
}

deny() { # reason: print a PreToolUse deny decision (JSON on stdout, exit 0)
  # Control characters (tabs, newlines) are not allowed raw in a JSON string: make them spaces.
  if [ -n "$child" ]; then extra='This headless daily-log run may only append to that note.'
  else extra='Read the clock with date +%H:%M right before the write. Writing a missing Summary with edit is allowed.'; fi
  why=$(printf '%s' "$1" | tr '\001-\037' '[ *]' | cut -c1-240 | sed 's/\\/\\\\/g; s/"/\\"/g')
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Daily log write blocked: %s. Local time now: %s on %s (%s). Correct form: write on daily/%s.md (under the vault root) with append true and content exactly the log line or lines, no leading blank line: - %s [%s] what you did; open: none (or the open questions). %s"}}\n' \
    "$why" "$hm" "$today" "$zone" "$today" "$hm" "$tag" "$extra"
  exit 0
}

# Minutes since midnight of HH:MM.
minutes() { h=${1%:*} m=${1#*:}; echo $(( ${h#0} * 60 + ${m#0} )); }

# Check appended log lines on stdin. Prints a reason for the first bad line, nothing if all pass.
check_lines() {
  last=-1
  while IFS= read -r line || [ -n "$line" ]; do
    line=$(printf '%s' "$line" | tr -d '\r')
    if [ -z "$(printf '%s' "$line" | tr -d ' \t')" ]; then
      printf 'blank line inside the content'; return
    fi
    if ! printf '%s\n' "$line" | grep -Eq '^- ([01][0-9]|2[0-3]):[0-5][0-9] \[[a-z0-9]+(-[a-z0-9]+)*\] [^ ].*; open: [^ ]'; then
      printf 'line does not match the format: %s' "$line"; return
    fi
    t=$(printf '%s' "$line" | cut -c3-7)
    d=$(( $(minutes "$t") - $(minutes "$hm") ))
    [ "$d" -lt 0 ] && d=$(( -d ))   # no wrap past midnight: at 00:01 the line is 00:0x in the new day's note
    if [ "$d" -gt 3 ]; then
      printf 'time %s is %s minutes from the local clock (%s): stamp the time of writing, read just now' "$t" "$d" "$hm"; return
    fi
    if [ "$(minutes "$t")" -lt "$last" ]; then
      printf 'times in one append must not go backwards (%s)' "$t"; return
    fi
    last=$(minutes "$t")
  done
}

# A Summary roll-up (CONTRACT.md section 4, step 8) is the only edit allowed on a daily note:
# old is the template placeholder, or the empty/absent Summary down to the ## Log heading, and
# new writes the Summary. Neither carries log lines. Arguments: old, new.
summary_edit() {
  old_lines=$(printf '%s\n' "$1" | tr -d '\r' | sed 's/[[:space:]]*$//' | grep -v '^$')
  new_lines=$(printf '%s\n' "$2" | tr -d '\r' | sed 's/[[:space:]]*$//' | grep -v '^$')
  nl='
'
  placeholder='(written the next day, max 3 lines)'
  case $old_lines in
    "$placeholder") middle=$new_lines ;;
    '## Log'|"## Summary$nl## Log"|"## Summary$nl$placeholder$nl## Log")
      [ "$(printf '%s\n' "$new_lines" | head -n 1)" = '## Summary' ] &&
        [ "$(printf '%s\n' "$new_lines" | tail -n 1)" = '## Log' ] || return 1
      middle=$(printf '%s\n' "$new_lines" | sed '1d;$d') ;;
    *) return 1 ;;
  esac
  ! printf '%s\n' "$middle" | grep -Eq '^#{1,6} |^- ([01][0-9]|2[0-3]):[0-5][0-9] |; open:'
}

pre_write() {
  tool=$(json_get tool_name)
  case $tool in
    *__write|*__edit) ;;
    *) return 0 ;;
  esac
  # A JSON null comes back as the text null.
  str() { v=$(json_get "$1"); [ "$v" = null ] || printf '%s' "$v"; }
  path=$(str path)
  [ -n "$path" ] || path=$(str identifier)
  path=${path#/}
  # In the headless daily-log run (child), every write other than the one allowed append is denied.
  only="the headless daily-log run may only append to daily/$today.md"
  date_re='[0-9]{4}-[0-9]{2}-[0-9]{2}'
  # A daily note: daily/DATE, or <user>/daily/DATE. Other people's trees (@alias/) and projects
  # that happen to be called daily are not guarded.
  daily=
  if printf '%s\n' "$path" | grep -Eq "^([^/@]+/)?daily/$date_re(\.md)?\$"; then
    case $path in projects/*|archive/*|info/*|meetings/*) ;; *) daily=1 ;; esac
  fi
  if [ -z "$daily" ]; then
    [ -n "$child" ] && deny "$only, not write $path"
    return 0
  fi
  note_date=$(printf '%s\n' "$path" | grep -Eo "$date_re(\.md)?\$" | cut -c1-10)
  append=$(json_get append)
  # Keep trailing newlines (a command substitution drops them): a trailing blank line counts.
  content=$(json_get content; printf x); content=${content%x}
  nl='
'
  case $tool in
    *__edit)
      [ -n "$child" ] && deny "$only; edit is not allowed there"
      summary_edit "$(json_get old)" "$(json_get new)" && return 0
      deny "edit on a daily note is allowed only to write a missing Summary (old: the template placeholder, or the empty Summary down to ## Log); add log lines with write and append true" ;;
  esac
  if [ "$append" != true ]; then
    [ -n "$child" ] && deny "$only; a write without append true is not allowed there"
    [ -n "$(str expected_checksum)" ] && deny "this write would replace daily/$note_date.md; add log lines with write and append true"
    # A new note holds no log lines and ends at the ## Log heading: not even a blank line after
    # it, or the first append lands after that blank line inside ## Log.
    after=$(printf '%s' "$content" | tr -d '\r' | sed -n '/^## Log[[:space:]]*$/,$p' | sed 1d | wc -l | tr -d ' ')
    [ "$after" -gt 0 ] && deny "the write that creates daily/$note_date.md must end with the ## Log heading line (no log lines, no blank line after it); create it from templates/daily.md, then append"
    return 0
  fi
  [ "$note_date" = "$today" ] || deny "log lines go only in today's note daily/$today.md, not daily/$note_date.md"
  case $content in
    "$nl"*|"$(printf '\r')"*|' '*|'	'*) deny "content starts with a blank line or whitespace" ;;
    '') deny "empty content" ;;
  esac
  why=$(printf '%s' "$content" | check_lines)
  [ -n "$why" ] && deny "$why"
  return 0
}

case $mode in
  session-start) session_start ;;
  pre-write) pre_write ;;
esac
exit 0
