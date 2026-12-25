#!/bin/sh
# Tests for hooks/vault-hook.sh with fake hook payloads. No model calls, no real config.
#   sh hosts/claude-code/tests/test-hooks.sh [scratch-dir]
set -u
root=$(cd "$(dirname "$0")/../../.." && pwd)
hook="$root/hooks/vault-hook.sh"
work=${1:-$(mktemp -d)}
mkdir -p "$work"
export CLAUDE_PLUGIN_OPTION_VAULT_HOOKS=true
unset VAULT_TOOLS_CHILD CLAUDE_PLUGIN_OPTION_VAULT_PROJECT
pass=0 fail=0

check() { # name, expected (0 = output must match regex, 1 = output must be empty), regex, output
  if [ "$2" = 1 ]; then
    if [ -z "$4" ]; then pass=$((pass+1)); else fail=$((fail+1)); printf 'FAIL %s: expected no output, got: %s\n' "$1" "$4"; fi
  else
    if printf '%s' "$4" | grep -Eq "$3"; then pass=$((pass+1)); else fail=$((fail+1)); printf 'FAIL %s: no match for %s in: %s\n' "$1" "$3" "$4"; fi
  fi
}

# SessionStart
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"startup"}' | sh "$hook" session-start)
check start-list 0 'MCP server `vault`' "$out"
check start-root 0 'whoami' "$out"
check start-tag 0 'agent tag is `claude-code`' "$out"
check start-reminders 0 'reminders\.md' "$out"
check start-contract 0 'CONTRACT\.md' "$out"
check start-tiers 0 '^- none: anything else, with normally nothing to write' "$out"
check start-tiers-decision 0 '^- light: .*state a decision or leave something open' "$out"
check start-tiers-failure 0 '^- full: .*earlier attempt, failure or result' "$out"
check start-mail-every-tier 0 'Waiting mail is received in every tier.*log line included' "$out"
check start-block 0 '==== End mail & reminders ====.*never .none due. unless' "$out"
check start-log-old-contract 0 '^Writing to the vault.*older than 1\.5\.0, write as that contract says; with tiers off, every action' "$out"
check start-tiers-version 0 'Contract version:.*1\.4\.0 or later' "$out"
check start-tiers-off 0 'Vault tiers: off' "$out"
check start-write-judgment 0 '^Writing to the vault.*you decide what is worth writing, and most tasks need no write' "$out"
check start-write-always 0 'Always write:.*remember, log or remind.*decision I state.*handoff.*correction.*waiting mail' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"compact"}' | sh "$hook" session-start)
check start-compact 0 'after compaction' "$out"
check start-compact-tiers 0 'tiers still apply.*you decide what is worth writing' "$out"
# Opt-in gate: without the vault_hooks option, SessionStart prints nothing.
out=$(printf '{}' | CLAUDE_PLUGIN_OPTION_VAULT_HOOKS= sh "$hook" session-start)
check start-noproject-silent 1 '' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"resume"}' | CLAUDE_PLUGIN_OPTION_VAULT_HOOKS= sh "$hook" session-start)
check start-noproject-resume-silent 1 '' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"compact"}' | env -u CLAUDE_PLUGIN_OPTION_VAULT_HOOKS sh "$hook" session-start)
check start-unset-project-compact-silent 1 '' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"resume"}' | sh "$hook" session-start)
check start-resume 0 'resumed session.*reminders\.md' "$out"
check start-resume-tiers 0 'pick the tier.*full one also re-reads' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"fork"}' | sh "$hook" session-start)
check start-fork 0 'resumed session' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"startup"}' | VAULT_TOOLS_CHILD=1 sh "$hook" session-start)
check start-child-silent 1 '' "$out"

out=$(printf '{}' | CLAUDE_PLUGIN_OPTION_VAULT_HOOKS=false sh "$hook" session-start)
check start-false-silent 1 '' "$out"
out=$(printf '{}' | CLAUDE_PLUGIN_OPTION_VAULT_HOOKS= CLAUDE_PLUGIN_OPTION_VAULT_PROJECT=memory sh "$hook" session-start)
check start-old-option 0 'Vault startup' "$out"

# SessionStart clock and note paths
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"startup"}' | VAULT_HOOK_NOW='2026-12-09 10:00' sh "$hook" session-start)
check start-clock 0 'Local clock now: 2026-12-09 10:00 \(this machine: [^)]*UTC[+-][0-9]{4}\)' "$out"
check start-paths 0 'today daily/2026-12-09\.md, yesterday daily/2026-12-08\.md' "$out"
check start-append-rule 0 '`append: true`.*; open: none' "$out"
check start-14-days 0 'last 14 days' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"compact"}' | VAULT_HOOK_NOW='2026-03-01 08:05' sh "$hook" session-start)
check start-compact-clock 0 'Local clock now: 2026-03-01 08:05' "$out"
check start-compact-yesterday 0 'yesterday daily/2026-02-28\.md' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"resume"}' | VAULT_HOOK_NOW='2026-12-09 10:00' sh "$hook" session-start)
check start-resume-clock 0 'Local clock now: 2026-12-09 10:00' "$out"

# PreToolUse on vault writes (pre-write). Clock fixed at 2026-12-09 10:00 unless noted.
P=mcp__claude_ai_vault
call_in() { # tool, path, extra JSON members
  printf '{"session_id":"p","hook_event_name":"PreToolUse","transcript_path":"/t/x.jsonl","tool_name":"%s__%s","tool_input":{"path":"%s"%s},"tool_use_id":"toolu_9"}' \
    "$P" "$1" "$2" "$3"
}
a_in() { call_in write "$1" ",\"content\":\"$2\",\"append\":true"; }        # append: path, content
w_in() { call_in write "$1" ",\"content\":\"$2\"${3:-}"; }                  # whole note: path, content, extra
e_in() { call_in edit "$1" ",\"old\":\"$2\",\"new\":\"$3\",\"expected_checksum\":\"abc\""; }
pre() { printf '%s' "$1" | VAULT_HOOK_NOW="${2:-2026-12-09 10:00}" sh "$hook" pre-write; }
deny='"permissionDecision":"deny"'
good='- 10:00 [claude-code] did x; open: none\n'
today=daily/2026-12-09.md

out=$(pre "$(a_in $today "$good")")
check pre-good 1 '' "$out"
out=$(pre "$(a_in $today '- 09:57 [claude-code] a; open: none\n- 10:03 [claude-code] b; open: who signs off?')")
check pre-good-two-lines-within-3min 1 '' "$out"
out=$(pre "$(a_in $today '- 09:56 [claude-code] late stamp; open: none')")
check pre-4min-off 0 "$deny.*09:56 is 4 minutes.*Local time now: 10:00 on 2026-12-09" "$out"
out=$(pre "$(a_in $today '- 18:00 [claude-code] utc stamp; open: none')")
check pre-utc-stamp 0 "$deny.*18:00 is 480 minutes" "$out"
out=$(pre "$(a_in $today '- 10:05 [claude-code] pre-stamped; open: none')")
check pre-future-stamp 0 "$deny" "$out"
out=$(pre "$(a_in $today '- 10:01 [claude-code] b; open: none\n- 10:00 [claude-code] a; open: none')")
check pre-backwards-in-one-append 0 "$deny.*backwards" "$out"
out=$(pre "$(a_in $today "\\n$good")")
check pre-leading-blank 0 "$deny.*starts with a blank line" "$out"
out=$(pre "$(a_in $today '- 10:00 [claude-code] a; open: none\n\n- 10:00 [claude-code] b; open: none')")
check pre-blank-inside 0 "$deny.*blank line inside" "$out"
out=$(pre "$(a_in $today "$good\\n")")
check pre-trailing-blank 0 "$deny.*blank line inside" "$out"
out=$(pre "$(a_in $today '- 10:00 [claude-code] no open clause')")
check pre-no-open 0 "$deny.*does not match the format" "$out"
out=$(pre "$(a_in $today '- 10:00 [claude-code] capital. Open: x')")
check pre-capital-open 0 "$deny" "$out"
out=$(pre "$(a_in $today '- [claude-code] no time; open: none')")
check pre-no-time 0 "$deny" "$out"
out=$(pre "$(a_in $today '- 10:00 untagged; open: none')")
check pre-no-tag 0 "$deny" "$out"
out=$(pre "$(a_in $today '')")
check pre-empty 0 "$deny.*empty content" "$out"
out=$(pre "$(a_in daily/2026-12-08.md "$good")")
check pre-not-today 0 "$deny.*daily/2026-12-09\.md, not daily/2026-12-08\.md" "$out"

# Paths: with or without the user folder, .md and a leading slash.
out=$(pre "$(a_in someone/daily/2026-12-09.md "$good")")
check pre-user-folder-good 1 '' "$out"
out=$(pre "$(a_in someone/daily/2026-12-09.md 'bad')")
check pre-user-folder-bad 0 "$deny" "$out"
out=$(pre "$(a_in /daily/2026-12-09 'bad')")
check pre-no-ext-leading-slash 0 "$deny" "$out"
out=$(pre "$(a_in @someone/daily/2026-12-08.md 'x')")
check pre-other-tree 1 '' "$out"
out=$(pre "$(a_in projects/daily/2026-12-08.md 'x')")
check pre-project-called-daily 1 '' "$out"
out=$(pre "$(a_in projects/demo/demo.md 'anything at all')")
check pre-other-note 1 '' "$out"
out=$(pre "$(a_in daily/weekly/2026-W49.md 'anything')")
check pre-weekly-note 1 '' "$out"
out=$(pre "$(a_in projects/meetings/2026-12-01.md '- some meeting note')")
check pre-dated-note-by-path 1 '' "$out"
out=$(printf '{"tool_name":"mcp__0a1b-uuid__write","tool_input":{"identifier":"daily/2026-12-09","content":"bad","append":true}}' | VAULT_HOOK_NOW='2026-12-09 10:00' sh "$hook" pre-write)
check pre-any-server-prefix-and-identifier 0 "$deny" "$out"
out=$(pre "$(call_in read $today ',"content":"bad"')")
check pre-read-ignored 1 '' "$out"
out=$(a_in $today 'bad' | CLAUDE_PLUGIN_OPTION_VAULT_HOOKS= VAULT_HOOK_NOW='2026-12-09 10:00' sh "$hook" pre-write)
check pre-not-opted-in 1 '' "$out"
out=$(pre "$(a_in $today '- 10:00 [claude-code] quoted \"path\": \"projects/x.md\", \"append\": false and a \\\\ path; open: none')")
check pre-keys-inside-content 1 '' "$out"
out=$(pre "$(a_in $today '- 23:59 [claude-code] around midnight; open: none')" '2026-12-09 00:01')
check pre-no-midnight-wrap 0 "$deny.*23:59 is 1438 minutes" "$out"
out=$(pre "$(a_in $today '- 23:59 [claude-code] late; open: none')" '2026-12-10 00:01')
check pre-midnight-old-note 0 "$deny.*daily/2026-12-10\.md" "$out"
out=$(pre "$(a_in daily/2026-12-10.md '- 00:00 [claude-code] new day; open: none')" '2026-12-10 00:01')
check pre-midnight-new-day 1 '' "$out"
out=$(pre "$(a_in $today '- 08:59 [claude-code] leading zeros; open: none')" '2026-12-09 09:01')
check pre-leading-zero-times 1 '' "$out"

# Edits: only the Summary roll-up.
old_day=daily/2026-12-07.md
ph='(written the next day, max 3 lines)'
out=$(pre "$(e_in $old_day "$ph" 'Shipped x. Reviewed y.')")
check pre-summary-placeholder 1 '' "$out"
out=$(pre "$(e_in $old_day '## Log' '## Summary\nShipped x.\n\n## Log')")
check pre-summary-heading 1 '' "$out"
out=$(pre "$(e_in $old_day '## Summary\n\n## Log' '## Summary\nShipped x.\n\n## Log')")
check pre-summary-empty 1 '' "$out"
out=$(pre "$(e_in $old_day "## Summary\\n$ph\\n\\n## Log" '## Summary\nShipped x.\n\n## Log')")
check pre-summary-placeholder-block 1 '' "$out"
out=$(pre "$(e_in $old_day "$ph" 'x\n- 09:00 [claude-code] sneaked; open: none')")
check pre-summary-with-log-line 0 "$deny.*missing Summary" "$out"
out=$(pre "$(e_in $old_day '## Log' '## Summary\nx\n\n## Log\n- 09:00 [claude-code] sneaked; open: none')")
check pre-insert-under-log 0 "$deny" "$out"
out=$(pre "$(e_in $old_day '## Log' '## Log\n- 09:00 [claude-code] sneaked; open: none')")
check pre-edit-log-heading 0 "$deny" "$out"
out=$(pre "$(e_in $today 'did x; open: none' 'did y; open: none')")
check pre-edit-log-line 0 "$deny.*edit on a daily note" "$out"
out=$(pre "$(e_in projects/demo/demo.md 'a' 'b')")
check pre-edit-other-note 1 '' "$out"

# Whole-note writes: create only, ending at ## Log.
tmpl='# 2026-12-09\n\n## Summary\n(written the next day, max 3 lines)\n\n## Log\n'
out=$(pre "$(w_in $today "$tmpl")")
check pre-write-create 1 '' "$out"
out=$(pre "$(w_in $today "$tmpl$good")")
check pre-write-with-log-line 0 "$deny.*no log lines" "$out"
out=$(pre "$(w_in $today "$tmpl" ',"expected_checksum":"abc"')")
check pre-write-checksum 0 "$deny.*replace" "$out"
out=$(pre "$(w_in $today "$tmpl" ',"expected_checksum":null')")
check pre-write-null-checksum 1 '' "$out"
out=$(pre "$(w_in $today "$good" ',"append":false')")
check pre-write-append-false 1 '' "$out"
out=$(pre "$(w_in $today "$tmpl\\n")")
check pre-write-blank-after-log 0 "$deny.*no blank line after it" "$out"
out=$(pre "$(w_in $today '# 2026-12-09\n\n## Summary\n\n## Log')")
check pre-write-no-final-newline 1 '' "$out"

# Inside the daily-log run (VAULT_TOOLS_CHILD=1) the guard still runs, strictly.
cpre() { printf '%s' "$1" | VAULT_TOOLS_CHILD=1 VAULT_HOOK_NOW='2026-12-09 10:00' sh "$hook" pre-write; }
out=$(cpre "$(a_in $today "$good")")
check pre-child-good-append 1 '' "$out"
out=$(cpre "$(a_in projects/demo/demo.md 'anything at all')")
check pre-child-non-daily-denied 0 "$deny.*headless daily-log run may only append" "$out"
out=$(cpre "$(a_in $today 'bad')")
check pre-child-bad-line 0 "$deny.*does not match the format" "$out"
out=$(cpre "$(a_in daily/2026-12-08.md "$good")")
check pre-child-not-today 0 "$deny.*not daily/2026-12-08\.md" "$out"
out=$(cpre "$(e_in $old_day "$ph" 'Shipped x.')")
check pre-child-no-summary-edit 0 "$deny.*edit is not allowed" "$out"
out=$(cpre "$(w_in $today 'x')")
check pre-child-write-denied 0 "$deny.*without append" "$out"
out=$(a_in projects/demo/demo.md 'x' | CLAUDE_PLUGIN_OPTION_VAULT_HOOKS= VAULT_TOOLS_CHILD=1 sh "$hook" pre-write)
check pre-child-not-opted-in 0 "$deny" "$out"
json_ok() { # name, output: must be a valid PreToolUse deny object
  if printf '%s' "$2" | python -c 'import json,sys; d=json.load(sys.stdin)["hookSpecificOutput"]; assert d["permissionDecision"]=="deny" and d["hookEventName"]=="PreToolUse"' 2>/dev/null ||
     printf '%s' "$2" | python3 -c 'import json,sys; d=json.load(sys.stdin)["hookSpecificOutput"]; assert d["permissionDecision"]=="deny" and d["hookEventName"]=="PreToolUse"' 2>/dev/null; then
    pass=$((pass+1)); else fail=$((fail+1)); printf 'FAIL %s: %s\n' "$1" "$2"; fi
}
json_ok pre-deny-json-valid "$(pre "$(a_in $today '- 11:00 [claude-code] x \"q\"; open: none')")"
json_ok pre-deny-json-tab "$(pre "$(a_in $today '- 10:00 [claude-code] did\tthing')")"
json_ok pre-child-deny-json-valid "$(cpre "$(a_in projects/demo/demo.md 'x')")"
# Real clock (no knob): a line stamped now in today's note passes.
real_today=$(date +%Y-%m-%d) real_hm=$(date +%H:%M)
out=$(a_in "daily/$real_today.md" "- $real_hm [claude-code] real clock; open: none" | sh "$hook" pre-write)
check pre-real-clock 1 '' "$out"

# No Stop reminder: nothing is registered for it, and the old mode is silent.
check no-stop-hook 1 '' "$(grep -E '"Stop"| stop\\?"' "$root/hooks/hooks.json")"
check stop-mode-silent 1 '' "$(printf '{}' | sh "$hook" stop)"

# Unknown mode and empty input never fail
printf '' | sh "$hook" nothing; check unknown-mode-exit0 0 '^0$' "$?"

printf '%s passed, %s failed (scratch: %s)\n' "$pass" "$fail" "$work"
[ "$fail" -eq 0 ]
