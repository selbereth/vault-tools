#!/bin/sh
# Tests for hooks/vault-hook.sh with fake hook payloads. No model calls, no real config.
#   sh hosts/claude-code/tests/test-hooks.sh [scratch-dir]
set -u
root=$(cd "$(dirname "$0")/../../.." && pwd)
hook="$root/hooks/vault-hook.sh"
work=${1:-$(mktemp -d)}
mkdir -p "$work/a b"
export CLAUDE_PLUGIN_DATA="$work/data"
export CLAUDE_PLUGIN_OPTION_VAULT_PROJECT=testproj
unset VAULT_TOOLS_CHILD
pass=0 fail=0

check() { # name, expected (0 = output must match regex, 1 = output must be empty), regex, output
  if [ "$2" = 1 ]; then
    if [ -z "$4" ]; then pass=$((pass+1)); else fail=$((fail+1)); printf 'FAIL %s: expected no output, got: %s\n' "$1" "$4"; fi
  else
    if printf '%s' "$4" | grep -Eq "$3"; then pass=$((pass+1)); else fail=$((fail+1)); printf 'FAIL %s: no match for %s in: %s\n' "$1" "$3" "$4"; fi
  fi
}

edit='{"type":"assistant","message":{"content":[{"type":"tool_use","id":"toolu_1","name":"Edit","input":{"file_path":"D:\\work\\proj\\src\\a.py"}}]}}'
dotedit='{"type":"assistant","message":{"content":[{"type":"tool_use","id":"toolu_2","name":"Write","input":{"file_path":"D:\\home\\u\\.claude\\notes.md"}}]}}'
bm='{"type":"assistant","message":{"content":[{"type":"tool_use","id":"toolu_3","name":"mcp__claude_ai_vault__bm_edit","input":{}}]}}'
bm_other='{"type":"assistant","message":{"content":[{"type":"tool_use","id":"toolu_4","name":"mcp__other_vault__bm_write","input":{}}]}}'
user='{"type":"user","message":{"content":"hello"}}'

printf '%s\n%s\n' "$user" "$edit" > "$work/a b/t-edit.jsonl"
printf '%s\n%s\n%s\n' "$user" "$edit" "$bm" > "$work/t-edit-bm.jsonl"
printf '%s\n%s\n%s\n' "$user" "$bm" "$edit" > "$work/t-bm-edit.jsonl"
printf '%s\n%s\n' "$user" "$dotedit" > "$work/t-dot.jsonl"
printf '%s\n%s\n%s\n' "$user" "$edit" "$bm_other" > "$work/t-other-prefix.jsonl"
printf '%s\n' "$user" > "$work/t-none.jsonl"

winpath() { # JSON-escaped native path when on Windows (cygpath), else the path as is
  if command -v cygpath >/dev/null 2>&1; then cygpath -w "$1" | sed 's/\\/\\\\/g'; else printf '%s' "$1"; fi
}
stop_in() { printf '{"session_id":"%s","hook_event_name":"Stop","transcript_path":"%s","stop_hook_active":%s}' "$1" "$(winpath "$2")" "$3"; }

# SessionStart
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"startup"}' | sh "$hook" session-start)
check start-list 0 'project: "testproj"' "$out"
check start-tag 0 'agent tag is `claude-code`' "$out"
check start-reminders 0 'reminders\.md' "$out"
check start-contract 0 'CONTRACT\.md' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"compact"}' | sh "$hook" session-start)
check start-compact 0 'after compaction' "$out"
# Opt-in gate: without the vault_project option, SessionStart and Stop print nothing.
out=$(printf '{}' | CLAUDE_PLUGIN_OPTION_VAULT_PROJECT= sh "$hook" session-start)
check start-noproject-silent 1 '' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"resume"}' | CLAUDE_PLUGIN_OPTION_VAULT_PROJECT= sh "$hook" session-start)
check start-noproject-resume-silent 1 '' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"compact"}' | env -u CLAUDE_PLUGIN_OPTION_VAULT_PROJECT sh "$hook" session-start)
check start-unset-project-compact-silent 1 '' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"resume"}' | sh "$hook" session-start)
check start-resume 0 'resumed session.*reminders\.md' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"fork"}' | sh "$hook" session-start)
check start-fork 0 'resumed session' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"startup"}' | VAULT_TOOLS_CHILD=1 sh "$hook" session-start)
check start-child-silent 1 '' "$out"

# Stop
out=$(stop_in s1 "$work/a b/t-edit.jsonl" false | sh "$hook" stop)
check stop-edit-blocks 0 '"decision":"block"' "$out"
out=$(stop_in s1 "$work/a b/t-edit.jsonl" false | sh "$hook" stop)
check stop-reminds-once 1 '' "$out"
out=$(stop_in s2 "$work/t-edit-bm.jsonl" false | sh "$hook" stop)
check stop-vault-after-edit 1 '' "$out"
out=$(stop_in s3 "$work/t-bm-edit.jsonl" false | sh "$hook" stop)
check stop-edit-after-vault 0 '"decision":"block"' "$out"
out=$(stop_in s4 "$work/a b/t-edit.jsonl" true | sh "$hook" stop)
check stop-active 1 '' "$out"
out=$(printf '{"session_id":"s5", "transcript_path": "%s",\n "stop_hook_active" : true}' "$(winpath "$work/a b/t-edit.jsonl")" | sh "$hook" stop)
check stop-active-spaced 1 '' "$out"
out=$(stop_in s6 "$work/t-dot.jsonl" false | sh "$hook" stop)
check stop-dotdir-ignored 1 '' "$out"
out=$(stop_in s7 "$work/t-other-prefix.jsonl" false | sh "$hook" stop)
check stop-any-prefix 1 '' "$out"
out=$(stop_in s8 "$work/t-none.jsonl" false | sh "$hook" stop)
check stop-no-edit 1 '' "$out"
out=$(stop_in s9 "$work/missing.jsonl" false | sh "$hook" stop)
check stop-missing-transcript 1 '' "$out"
out=$(stop_in s11 "$work/a b/t-edit.jsonl" false | VAULT_TOOLS_CHILD=1 sh "$hook" stop)
check stop-child-silent 1 '' "$out"
out=$(stop_in s12 "$work/a b/t-edit.jsonl" false | CLAUDE_PLUGIN_DATA= sh "$hook" stop)
check stop-no-data-dir 1 '' "$out"
out=$(stop_in s13 "$work/a b/t-edit.jsonl" false | CLAUDE_PLUGIN_OPTION_VAULT_PROJECT= sh "$hook" stop)
check stop-noproject-silent 1 '' "$out"
out=$(stop_in s14 "$work/a b/t-edit.jsonl" false | env -u CLAUDE_PLUGIN_OPTION_VAULT_PROJECT sh "$hook" stop)
check stop-unset-project-silent 1 '' "$out"
out=$(stop_in s10 "$work/a b/t-edit.jsonl" false | sh "$hook" stop)
if printf '%s' "$out" | python -c 'import json,sys; json.load(sys.stdin)' 2>/dev/null ||
   printf '%s' "$out" | python3 -c 'import json,sys; json.load(sys.stdin)' 2>/dev/null; then
  pass=$((pass+1)); else fail=$((fail+1)); printf 'FAIL stop-json-valid: %s\n' "$out"; fi

# SessionStart clock and note paths
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"startup"}' | VAULT_HOOK_NOW='2026-12-09 10:00' sh "$hook" session-start)
check start-clock 0 'Local clock now: 2026-12-09 10:00 \(this machine: [^)]*UTC[+-][0-9]{4}\)' "$out"
check start-paths 0 'today daily/2026-12-09\.md, yesterday daily/2026-12-08\.md' "$out"
check start-append-rule 0 'command `append`.*; open: none' "$out"
check start-14-days 0 'last 14 days' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"compact"}' | VAULT_HOOK_NOW='2026-03-01 08:05' sh "$hook" session-start)
check start-compact-clock 0 'Local clock now: 2026-03-01 08:05' "$out"
check start-compact-yesterday 0 'yesterday daily/2026-02-28\.md' "$out"
out=$(printf '{"session_id":"s","hook_event_name":"SessionStart","source":"resume"}' | VAULT_HOOK_NOW='2026-12-09 10:00' sh "$hook" session-start)
check start-resume-clock 0 'Local clock now: 2026-12-09 10:00' "$out"

# PreToolUse on vault writes (pre-write). Clock fixed at 2026-12-09 10:00 unless noted.
P=mcp__claude_ai_vault
edit_in() { # tool, identifier, command, JSON-escaped content, [extra JSON members]
  printf '{"session_id":"p","hook_event_name":"PreToolUse","tool_name":"%s","tool_input":{"project":"testproj","identifier":"%s","command":"%s","content":"%s"%s},"tool_use_id":"toolu_9"}' \
    "$1" "$2" "$3" "$4" "${5:-}"
}
pre() { printf '%s' "$1" | VAULT_HOOK_NOW="${2:-2026-12-09 10:00}" sh "$hook" pre-write; }
deny='"permissionDecision":"deny"'
good='- 10:00 [claude-code] did x; open: none\n'

out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append "$good")")
check pre-good 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 09:57 [claude-code] a; open: none\n- 10:03 [claude-code] b; open: who signs off?')")
check pre-good-two-lines-within-3min 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 09:56 [claude-code] late stamp; open: none')")
check pre-4min-off 0 "$deny.*09:56 is 4 minutes.*Local time now: 10:00 on 2026-12-09" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 18:00 [claude-code] utc stamp; open: none')")
check pre-utc-stamp 0 "$deny.*18:00 is 480 minutes" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 10:05 [claude-code] pre-stamped; open: none')")
check pre-future-stamp 0 "$deny" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 10:01 [claude-code] b; open: none\n- 10:00 [claude-code] a; open: none')")
check pre-backwards-in-one-append 0 "$deny.*backwards" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append "\\n$good")")
check pre-leading-blank 0 "$deny.*starts with a blank line" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 10:00 [claude-code] a; open: none\n\n- 10:00 [claude-code] b; open: none')")
check pre-blank-inside 0 "$deny.*blank line inside" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 10:00 [claude-code] no open clause')")
check pre-no-open 0 "$deny.*does not match the format" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 10:00 [claude-code] capital. Open: x')")
check pre-capital-open 0 "$deny" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- [claude-code] no time; open: none')")
check pre-no-time 0 "$deny" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 10:00 untagged; open: none')")
check pre-no-tag 0 "$deny" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '')")
check pre-empty 0 "$deny.*empty content" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md find_replace "$good" ',"find_text":"## Log\n"')")
check pre-find-replace-log 0 "$deny.*find_replace" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md insert_after_section "$good" ',"section":"Log"')")
check pre-insert-after 0 "$deny.*insert_after_section" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md prepend "$good")")
check pre-prepend 0 "$deny.*got prepend" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md replace_section "$good" ',"section":"Log"')")
check pre-replace-log 0 "$deny.*replace_section Log" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-08.md append "$good")")
check pre-not-today 0 "$deny.*daily/2026-12-09\.md, not daily/2026-12-08\.md" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-07.md replace_section 'Shipped x. Reviewed y.' ',"section":"Summary"')")
check pre-summary-rollup 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-07.md find_replace 'Shipped x.' ',"find_text":"(written the next day, max 3 lines)"')")
check pre-summary-placeholder 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-07.md insert_before_section '## Summary\nShipped x.\n' ',"section":"Log"')")
check pre-summary-heading 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-07.md replace_section 'x\n- 09:00 [claude-code] sneaked; open: none' ',"section":"Summary"')")
check pre-summary-with-log-line 0 "$deny.*Summary edit" "$out"
out=$(pre "$(edit_in ${P}__bm_edit projects/demo/demo.md append 'anything at all')")
check pre-other-note 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/weekly/2026-W49.md append 'anything')")
check pre-weekly-note 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit testproj/daily/2026-12-09 append 'bad')")
check pre-project-prefix-no-ext 0 "$deny" "$out"
out=$(pre "$(edit_in ${P}__bm_edit 2026-12-09 append 'bad')")
check pre-title-identifier 0 "$deny.*bare date title.*daily/2026-12-09" "$out"
out=$(pre "$(edit_in ${P}__bm_edit 2026-12-01 append '- some meeting note')")
check pre-bare-date-asks-for-path 0 "$deny.*by its folder path" "$out"
out=$(pre "$(edit_in ${P}__bm_edit projects/meetings/2026-12-01.md append '- some meeting note')")
check pre-dated-note-by-path 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-08 append 'anything' | sed 's/"testproj"/"otherproj"/')")
check pre-other-project 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-08 append 'anything' | sed 's/"testproj"/"ws\/TestProj"/')")
check pre-workspace-qualified-project 0 "$deny" "$out"
out=$(pre "$(edit_in ${P}__bm_edit otherproj/daily/2026-12-08 append 'anything' | sed 's/"project":"testproj",//')")
check pre-other-project-prefix 1 '' "$out"
out=$(edit_in ${P}__bm_edit daily/2026-12-08 append 'anything' | CLAUDE_PLUGIN_OPTION_VAULT_PROJECT= VAULT_HOOK_NOW='2026-12-09 10:00' sh "$hook" pre-write)
check pre-no-project-option 1 '' "$out"
out=$(pre "$(edit_in mcp__other_vault__bm_edit daily/2026-12-09.md append 'bad')")
check pre-any-server-prefix 0 "$deny" "$out"
out=$(pre "$(edit_in ${P}__bm_read daily/2026-12-09.md append 'bad')")
check pre-read-ignored 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 10:00 [claude-code] quoted \"identifier\": \"projects/x.md\", \"command\": \"append\" and a \\\\ path; open: none')")
check pre-keys-inside-content 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 23:59 [claude-code] around midnight; open: none')" '2026-12-09 00:01')
check pre-no-midnight-wrap 0 "$deny.*23:59 is 1438 minutes" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 23:59 [claude-code] late; open: none')" '2026-12-10 00:01')
check pre-midnight-old-note 0 "$deny.*daily/2026-12-10\.md" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-10.md append '- 00:00 [claude-code] new day; open: none')" '2026-12-10 00:01')
check pre-midnight-new-day 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append "$good\\n")")
check pre-trailing-blank 0 "$deny.*blank line inside" "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append "$good")")
check pre-one-trailing-newline 1 '' "$out"
out=$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 08:59 [claude-code] leading zeros; open: none')" '2026-12-09 09:01')
check pre-leading-zero-times 1 '' "$out"
# Inside the daily-log run (VAULT_TOOLS_CHILD=1) the guard still runs, strictly.
cpre() { printf '%s' "$1" | VAULT_TOOLS_CHILD=1 VAULT_HOOK_NOW='2026-12-09 10:00' sh "$hook" pre-write; }
out=$(cpre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append "$good")")
check pre-child-good-append 1 '' "$out"
out=$(cpre "$(edit_in ${P}__bm_edit projects/demo/demo.md append 'anything at all')")
check pre-child-non-daily-denied 0 "$deny.*headless daily-log run may only append" "$out"
out=$(cpre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append 'bad')")
check pre-child-bad-line 0 "$deny.*does not match the format" "$out"
out=$(cpre "$(edit_in ${P}__bm_edit daily/2026-12-08.md append "$good")")
check pre-child-not-today 0 "$deny.*not daily/2026-12-08\.md" "$out"
out=$(cpre "$(edit_in ${P}__bm_edit daily/2026-12-07.md replace_section 'Shipped x.' ',"section":"Summary"')")
check pre-child-no-summary-edit 0 "$deny.*got replace_section" "$out"
out=$(cpre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append "$good" | sed 's/"testproj"/"otherproj"/')")
check pre-child-other-project 0 "$deny.*in project testproj" "$out"
out=$(printf '{"tool_name":"%s__bm_write","tool_input":{"project":"testproj","identifier":"daily/2026-12-09.md","content":"x"}}' "$P" | VAULT_TOOLS_CHILD=1 sh "$hook" pre-write)
check pre-child-write-denied 0 "$deny.*bm_write is not allowed" "$out"
out=$(edit_in ${P}__bm_edit projects/demo/demo.md append 'x' | CLAUDE_PLUGIN_OPTION_VAULT_PROJECT= VAULT_TOOLS_CHILD=1 sh "$hook" pre-write)
check pre-child-no-project-option 0 "$deny" "$out"
w_in() { # identifier, JSON-escaped content, [extra]
  printf '{"tool_name":"%s__bm_write","tool_input":{"project":"testproj","identifier":"%s","content":"%s"%s}}' "$P" "$1" "$2" "${3:-}"
}
tmpl='# 2026-12-09\n\n## Summary\n(written the next day, max 3 lines)\n\n## Log\n'
out=$(pre "$(w_in daily/2026-12-09.md "$tmpl")")
check pre-write-create 1 '' "$out"
out=$(pre "$(w_in daily/2026-12-09.md "$tmpl$good")")
check pre-write-with-log-line 0 "$deny.*no log lines" "$out"
out=$(pre "$(w_in daily/2026-12-09.md "$tmpl" ',"overwrite":true')")
check pre-write-overwrite 0 "$deny.*overwrite" "$out"
out=$(pre "$(w_in daily/2026-12-09.md "$tmpl" ',"expected_checksum":"abc"')")
check pre-write-checksum 0 "$deny.*replace" "$out"
out=$(printf '{"tool_name":"%s__bm_write","tool_input":{"project":"testproj","title":"2026-12-09","directory":"daily","content":"%s"}}' "$P" "$tmpl$good" | VAULT_HOOK_NOW='2026-12-09 10:00' sh "$hook" pre-write)
check pre-write-title-directory 0 "$deny" "$out"
out=$(printf '{"tool_name":"%s__bm_write","tool_input":{"project":"testproj","identifier":null,"directory":"daily","title":"2026-12-09","content":"%s"}}' "$P" "$tmpl- 20:30 [claude-code] x\n" | VAULT_HOOK_NOW='2026-12-09 14:30' sh "$hook" pre-write)
check pre-write-null-identifier 0 "$deny.*no log lines" "$out"
out=$(pre "$(w_in daily/2026-12-09.md "$tmpl" ',"expected_checksum":null')")
check pre-write-null-checksum 1 '' "$out"
out=$(pre "$(w_in daily/2026-12-09.md "$tmpl\\n")")
check pre-write-blank-after-log 0 "$deny.*no blank line after it" "$out"
out=$(pre "$(w_in daily/2026-12-09.md '# 2026-12-09\n\n## Summary\n\n## Log')")
check pre-write-no-final-newline 1 '' "$out"
json_ok() { # name, output: must be a valid PreToolUse deny object
  if printf '%s' "$2" | python -c 'import json,sys; d=json.load(sys.stdin)["hookSpecificOutput"]; assert d["permissionDecision"]=="deny" and d["hookEventName"]=="PreToolUse"' 2>/dev/null ||
     printf '%s' "$2" | python3 -c 'import json,sys; d=json.load(sys.stdin)["hookSpecificOutput"]; assert d["permissionDecision"]=="deny" and d["hookEventName"]=="PreToolUse"' 2>/dev/null; then
    pass=$((pass+1)); else fail=$((fail+1)); printf 'FAIL %s: %s\n' "$1" "$2"; fi
}
json_ok pre-deny-json-valid "$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 11:00 [claude-code] x \"q\"; open: none')")"
json_ok pre-deny-json-tab "$(pre "$(edit_in ${P}__bm_edit daily/2026-12-09.md append '- 10:00 [claude-code] did\tthing')")"
json_ok pre-child-deny-json-valid "$(cpre "$(edit_in ${P}__bm_edit projects/demo/demo.md append 'x')")"
# Real clock (no knob): a line stamped now in today's note passes.
real_today=$(date +%Y-%m-%d) real_hm=$(date +%H:%M)
out=$(printf '%s' "$(edit_in ${P}__bm_edit "daily/$real_today.md" append "- $real_hm [claude-code] real clock; open: none")" | sh "$hook" pre-write)
check pre-real-clock 1 '' "$out"

# Unknown mode and empty input never fail
printf '' | sh "$hook" nothing; check unknown-mode-exit0 0 '^0$' "$?"

printf '%s passed, %s failed (scratch: %s)\n' "$pass" "$fail" "$work"
[ "$fail" -eq 0 ]
