#!/bin/sh
# Claude Code hooks for a vault that follows the vault contract.
# POSIX sh only: it runs under sh on macOS/Linux and under Git Bash on Windows.
#
#   session-start  SessionStart: print the startup reading list (becomes context); a short
#                  reminder after compaction, and a re-check list on resume or fork
#   pre-write      PreToolUse on bm_edit/bm_write: deny a daily-note write that breaks the log rules
#                  (CONTRACT.md section 3): not an append, a leading blank line, a bad line format,
#                  or a time more than 3 minutes from the local clock. Only for the vault project
#                  (plugin option vault_project); notes in other Basic Memory projects pass
#   stop           Stop: if files were edited after the last vault write, ask once to update the vault
#
# Opt-in: every mode does nothing until the plugin option vault_project is set, so installing or
# updating the plugin changes nothing on its own.
# Plugin options arrive as CLAUDE_PLUGIN_OPTION_<KEY>. State goes in CLAUDE_PLUGIN_DATA; without
# it, stop does nothing (no shared /tmp fallback).
# VAULT_TOOLS_CHILD=1 marks a headless daily-log run (this plugin starts none). Only pre-write
# runs there, in a strict form: it denies every bm_edit/bm_write except an append to
# daily/<today>.md whose lines pass the checks. The other modes do nothing there.
# Test knob: VAULT_HOOK_NOW='YYYY-MM-DD HH:MM' replaces the clock.

mode=$1
input=$(cat)

child=${VAULT_TOOLS_CHILD:-}
# The headless daily-log run gets only the write guard, in its strict form.
[ -z "$child" ] || [ "$mode" = pre-write ] || exit 0
# Opt-in gate: without the vault_project option, SessionStart and Stop stay silent.
[ -n "${CLAUDE_PLUGIN_OPTION_VAULT_PROJECT:-}" ] || [ "$mode" = pre-write ] || exit 0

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

project=${CLAUDE_PLUGIN_OPTION_VAULT_PROJECT:-}
tag=claude-code
state_dir=${CLAUDE_PLUGIN_DATA:-}

session_key() {
  field session_id | tr -c 'A-Za-z0-9_-' '_'
}

# Local clock: date and time (VAULT_HOOK_NOW overrides both, for tests), zone and UTC offset.
now=${VAULT_HOOK_NOW:-$(date '+%Y-%m-%d %H:%M')}
today=${now% *}
hm=${now#* }
zone="$(date +%Z 2>/dev/null), UTC$(date +%z 2>/dev/null)"
yesterday=$(date -d "$today -1 day" +%Y-%m-%d 2>/dev/null ||
  date -j -v-1d -f %Y-%m-%d "$today" +%Y-%m-%d 2>/dev/null || printf 'the day before %s' "$today")

clock_line() {
  printf 'Local clock now: %s %s (this machine: %s). Daily notes: today daily/%s.md, yesterday daily/%s.md. The vault README'"'"'s Time zone line is the owner'"'"'s zone; if it differs from this machine'"'"'s, say so before writing log times.\n' \
    "$today" "$hm" "$zone" "$today" "$yesterday"
}

session_start() {
  source=$(field source)
  clock_line
  if [ "$source" = resume ] || [ "$source" = fork ]; then
    cat <<EOF
Vault (resumed session): time may have passed since this session last ran. Before answering, get the real time with \`date\`, re-read reminders.md and today's daily note (daily/YYYY-MM-DD.md) in the vault (Basic Memory project \`$project\`), and report every due open reminder in the Mail & reminders block (CONTRACT.md section 4), or its one-line none-due form. If the date changed, also do the roll-ups in CONTRACT.md section 4. Keep following CONTRACT.md; your agent tag is \`$tag\`. If the vault cannot be reached, say so.
EOF
    return
  fi
  if [ "$source" = compact ]; then
    cat <<EOF
Vault (after compaction): you already ran the startup routine in this session. Keep following CONTRACT.md in the vault (Basic Memory project \`$project\`, agent tag \`$tag\`). Log each action at the end of today's daily note with bm_edit command \`append\`: \`- HH:MM [$tag] what you did; open: none\` (or the open questions), HH:MM read with \`date +%H:%M\` right before the write.
EOF
    return
  fi
  cat <<EOF
Vault startup (vault-tools plugin). The vault is a Basic Memory MCP server; its rules are CONTRACT.md at the vault root, and they win over anything here. Pass \`project: "$project"\` on every bm_* call. Your agent tag is \`$tag\`; if info/agents.md has no row for it, add your row before your first log line (CONTRACT.md section 2). If the bm_* tools are deferred, load them with ToolSearch first.

Before answering the first message, in this order:
1. The local clock above is the time at session start. Before each log line, read it again with \`date +%H:%M\`. Do not guess it, round it or take it from tool output (often UTC).
2. Read README.md, then CONTRACT.md (the rules), then reminders.md.
3. Report every due open reminder, and any mail, in the Mail & reminders block of your first reply (CONTRACT.md section 4; with nothing due, the one line \`==== Mail & reminders: none due ====\`).
4. Read todo.md and projects/index.md.
5. Read today's and yesterday's daily notes (paths above).
6. If the README says the mail module is on, read projects/shared/shared.md and check your inbox.
7. Open a project hub only when the work touches that project.
8. Roll-ups as CONTRACT.md section 4 says: a missing ## Summary for any day in the last 14 days that has a log, and last week's weekly note.

Daily log (CONTRACT.md section 3): one line per action, appended at the end of ## Log with bm_edit command \`append\`, content exactly \`- HH:MM [$tag] what you did; open: none\` (or the open questions), no leading blank line. HH:MM is the local time when you write the line. A PreToolUse hook of this plugin denies daily-note writes that break this; after a write, read the end of the note back and check the line.

If the vault cannot be reached, say so in your first reply. Never guess what is in it.
EOF
}

deny() { # reason: print a PreToolUse deny decision (JSON on stdout, exit 0)
  # Control characters (tabs, newlines) are not allowed raw in a JSON string: make them spaces.
  if [ -n "$child" ]; then extra='This headless daily-log run may only append to that note.'
  else extra='Read the clock with date +%H:%M right before the write. Summary edits (replace_section Summary) are allowed.'; fi
  why=$(printf '%s' "$1" | tr '\001-\037' '[ *]' | cut -c1-240 | sed 's/\\/\\\\/g; s/"/\\"/g')
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Daily log write blocked: %s. Local time now: %s on %s (%s). Correct form: bm_edit on daily/%s.md with command append and content exactly one line per action, no leading blank line: - %s [%s] what you did; open: none (or the open questions). %s"}}\n' \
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

pre_write() {
  tool=$(json_get tool_name)
  case $tool in
    *__bm_edit|*__bm_write) ;;
    *) return 0 ;;
  esac
  # A JSON null (bm_write's identifier defaults to null) comes back as the text null.
  str() { v=$(json_get "$1"); [ "$v" = null ] || printf '%s' "$v"; }
  id=$(str identifier)
  if [ -z "$id" ]; then
    dir=$(str directory) title=$(str title)
    id="${dir%/}/$title"
  fi
  id=${id#memory://}
  date_re='[0-9]{4}-[0-9]{2}-[0-9]{2}'
  # In the headless daily-log run (child), every write other than the one allowed append is denied.
  only="the headless daily-log run may only append to daily/$today.md"
  printf '%s\n' "$id" | grep -Eq "(^|/)daily/$date_re(\.md)?\$|^$date_re(\.md)?\$" || {
    [ -n "$child" ] && deny "$only, not write $id"; return 0; }
  # Only the vault project is guarded. Without the option set, which project is the vault is unknown.
  if [ -n "${CLAUDE_PLUGIN_OPTION_VAULT_PROJECT:-}" ]; then
    want=$(printf '%s' "$CLAUDE_PLUGIN_OPTION_VAULT_PROJECT" | tr 'A-Z' 'a-z')
    got=$(str project | tr 'A-Z' 'a-z')
    if [ -z "$got" ]; then
      case $id in */daily/*) got=${id%%/daily/*}; got=${got##*/} ;; esac  # '<project>/daily/...'
    fi
    case $got in ''|"$want"|*/"$want") ;; *) [ -n "$child" ] && deny "$only in project $want"; return 0 ;; esac
  elif [ -z "$child" ]; then
    return 0
  fi
  # A bare date is a title, and Basic Memory resolves titles in any folder: the hook cannot tell
  # a daily note from another note with a date title, so it asks for the path.
  if printf '%s\n' "$id" | grep -Eq "^$date_re(\.md)?\$"; then
    deny "the identifier $id is a bare date title, which may name a note in any folder; address daily notes by path (daily/$id), and any other note with a date title by its folder path"
  fi
  note_date=$(printf '%s\n' "$id" | grep -Eo "$date_re(\.md)?\$" | cut -c1-10)
  # Keep trailing newlines (a command substitution drops them): a trailing blank line counts.
  content=$(json_get content; printf x); content=${content%x}
  nl='
'
  case $tool in
    *__bm_write)
      [ -n "$child" ] && deny "$only; bm_write is not allowed there"
      [ "$(json_get overwrite)" = true ] && deny "bm_write would overwrite daily/$note_date.md; add log lines with bm_edit append"
      [ -n "$(str expected_checksum)" ] && deny "bm_write would replace daily/$note_date.md; add log lines with bm_edit append"
      # A new note holds no log lines and ends at the ## Log heading: not even a blank line after
      # it, or the first append lands after that blank line inside ## Log.
      after=$(printf '%s' "$content" | tr -d '\r' | sed -n '/^## Log[[:space:]]*$/,$p' | sed 1d | wc -l | tr -d ' ')
      [ "$after" -gt 0 ] && deny "the write that creates daily/$note_date.md must end with the ## Log heading line (no log lines, no blank line after it); create it from templates/daily.md, then append"
      return 0 ;;
  esac
  cmd=$(json_get command) sec=$(json_get section)
  [ -n "$child" ] && [ "$cmd" != append ] && deny "$only, got ${cmd:-no command}"
  # Summary roll-ups (CONTRACT.md section 4, step 8) are the only other edits allowed:
  # replace_section Summary, find_replace of the template placeholder, or adding a missing
  # '## Summary' heading with insert_before_section Log. They carry no log lines.
  summary_only() {
    printf '%s\n' "$content" | tr -d '\r' | { if [ -n "${1:-}" ]; then sed 1d; else cat; fi; } | grep -Eq '^#{1,6} |^- ([01][0-9]|2[0-3]):[0-5][0-9] ' &&
      deny "a Summary edit must not contain headings or log lines"
    return 0
  }
  case $cmd in
    append) ;;
    replace_section)
      case $sec in Summary|'## Summary') summary_only; return 0 ;; esac
      deny "only append (or a Summary roll-up) is allowed on a daily note, got replace_section $sec" ;;
    find_replace)
      [ "$(json_get find_text)" = '(written the next day, max 3 lines)' ] && { summary_only; return 0; }
      deny "find_replace on a daily note is allowed only for the Summary placeholder; add log lines with append" ;;
    insert_before_section)
      case $sec in Log|'## Log')
        case $content in '## Summary'*) summary_only skip-heading; return 0 ;; esac ;;
      esac
      deny "only append (or a Summary roll-up) is allowed on a daily note, got insert_before_section $sec" ;;
    *) deny "only append is allowed on a daily note, got ${cmd:-no command}; never insert or find_replace in ## Log" ;;
  esac
  [ "$note_date" = "$today" ] || deny "log lines go only in today's note daily/$today.md, not daily/$note_date.md"
  case $content in
    "$nl"*|"$(printf '\r')"*|' '*|'	'*) deny "content starts with a blank line or whitespace" ;;
    '') deny "empty content" ;;
  esac
  why=$(printf '%s' "$content" | check_lines)
  [ -n "$why" ] && deny "$why"
  return 0
}

stop() {
  [ -n "$state_dir" ] || return 0
  printf '%s' "$input" | tr -d '\n' | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && return 0
  t=$(field transcript_path)
  [ -n "$t" ] && [ -f "$t" ] || return 0
  # Last file edit (outside any .claude directory) and last vault write, as transcript line numbers.
  last_edit=$(grep -n -E '"type":"tool_use","id":"[^"]*","name":"(Edit|Write|MultiEdit|NotebookEdit)"' "$t" |
    grep -v -E '"(file|notebook)_path":"[^"]*(/|\\\\)\.claude(/|\\\\)' | tail -n 1 | cut -d: -f1)
  [ -n "$last_edit" ] || return 0
  last_vault=$(grep -n -E '"name":"mcp__[^"]*__bm_(write|edit)"' "$t" | tail -n 1 | cut -d: -f1)
  [ -n "$last_vault" ] && [ "$last_vault" -gt "$last_edit" ] && return 0
  # Remind once per new edit, not on every turn end.
  marker="$state_dir/stop-$(session_key)"
  reminded=$(cat "$marker" 2>/dev/null)
  [ -n "$reminded" ] && [ "$reminded" -ge "$last_edit" ] 2>/dev/null && return 0
  mkdir -p "$state_dir" 2>/dev/null && printf '%s\n' "$last_edit" > "$marker"
  printf '%s\n' "{\"decision\":\"block\",\"reason\":\"Vault reminder: you changed files since the last vault update. If this work is worth recording, append it at the end of today's daily note with bm_edit append (- HH:MM [$tag] what you did; open: none or the questions, HH:MM from date +%H:%M right before the write) and update the project hub's ## Now, following CONTRACT.md. If not, say so in one line and stop.\"}"
}

case $mode in
  session-start) session_start ;;
  pre-write) pre_write ;;
  stop) stop ;;
esac
exit 0
