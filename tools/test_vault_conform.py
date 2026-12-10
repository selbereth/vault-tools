import re
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

import stamp_scaffold  # noqa: E402
import vault_conform  # noqa: E402

TODAY = "2026-12-09"  # fixed "today" so that the Summary rule does not depend on the run date
ADOPTED = "2026-12-01"
VERSION = vault_conform.CHECKER_VERSION
MAJOR, MINOR, _ = (int(x) for x in VERSION.split("."))


class ConformTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.vault = self.tmp / "v"

    def stamp(self, mail=False):
        args = [str(self.vault), "--owner", "Alex", "--project", "demo", "--timezone", "Europe/Berlin"]
        if mail:
            args += ["--mail", "--other", "Robin"]
        self.assertEqual(stamp_scaffold.main(args), 0)
        self.set_adopted(ADOPTED)  # fixed, so results do not depend on the run date

    def write(self, rel, text):
        p = self.vault / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text, encoding="utf-8")

    def check(self, mail=False):
        return vault_conform.check(self.vault, mail=mail, today=TODAY)

    def probs(self, mail=False):
        return self.check(mail)[0]

    def warns(self, mail=False):
        return self.check(mail)[1]

    def two_agents(self):
        self.write("info/agents.md", "| Tag | Agent | Host | Added |\n|---|---|---|---|\n"
                   "| a-one | A | host | 2026-01-01 |\n| b2 | B | host | 2026-01-02 |\n")

    def test_scaffold_passes(self):
        self.stamp()
        self.assertEqual(self.probs(), [])

    def test_scaffold_with_mail_passes(self):
        self.stamp(mail=True)
        self.assertEqual(self.probs(mail=True), [])

    def test_mail_missing_fails(self):
        self.stamp()
        self.assertTrue(any("shared.md" in p for p in self.probs(mail=True)))

    def test_stamp_refuses_non_empty(self):
        self.stamp()
        self.assertEqual(stamp_scaffold.main([str(self.vault), "--owner", "Alex", "--project", "demo",
                                              "--timezone", "UTC"]), 1)

    def test_stamp_leaves_no_tokens_and_names_owner(self):
        self.stamp(mail=True)
        for f in self.vault.rglob("*"):
            self.assertNotIn("{{", str(f.relative_to(self.vault)))
            if f.is_file() and f.suffix == ".md":
                self.assertNotIn("{{", f.read_text(encoding="utf-8"))
        self.assertTrue((self.vault / "projects/shared/to-robin").is_dir())
        self.assertTrue((self.vault / "projects/shared/alex").is_dir())
        self.assertEqual(list(self.vault.rglob(".gitkeep")), [])
        readme = (self.vault / "README.md").read_text(encoding="utf-8")
        self.assertIn("- Mail module: on", readme)
        self.assertIn("- Basic Memory project name: demo", readme)

    def test_missing_required_file(self):
        self.stamp()
        (self.vault / "reminders.md").unlink()
        self.assertIn("reminders.md: required file missing", self.probs())

    def test_version_mismatch(self):
        self.stamp()
        p = self.vault / "README.md"
        p.write_text(p.read_text(encoding="utf-8").replace("Contract version: %s" % VERSION, "Contract version: 0.9.0"), encoding="utf-8")
        self.assertTrue(any("0.9.0" in x for x in self.probs()))

    def test_contract_without_semver(self):
        self.stamp()
        self.write("CONTRACT.md", "---\ncontract_version: one\n---\n")
        self.assertTrue(any("contract_version" in x for x in self.probs()))

    def test_bad_log_line(self):
        self.stamp()
        self.write("daily/2026-12-09.md", "# 2026-12-09\n\n## Summary\nx\n\n## Log\n- 25:99 [a] bad time; open: none\n- 10:00 [a] ok; open: none\n")
        probs = self.probs()
        self.assertEqual(len(probs), 1)
        self.assertIn("daily/2026-12-09.md:7", probs[0])

    def test_tag_required_with_two_agents(self):
        self.stamp()
        self.two_agents()
        self.write("daily/2026-12-09.md", "## Summary\n\n## Log\n- 10:00 no tag here; open: none\n- 10:01 [a-one] fine; open: none\n")
        probs = self.probs()
        self.assertEqual(len(probs), 1)
        self.assertIn("tag required", probs[0])

    def test_untagged_ok_in_single_agent_vault(self):
        self.stamp()
        self.write("daily/2026-12-09.md", "## Summary\n\n## Log\n- 10:00 no tag here; open: none\n")
        self.assertEqual(self.probs(), [])

    def test_unregistered_tag(self):
        self.stamp()
        self.two_agents()
        self.write("todo.md", "# Needs Alex's answer\n\n## Open\n- [ ] 2026-12-09 [ghost] who?\n")
        self.assertTrue(any("[ghost]" in x for x in self.probs()))

    def test_bad_todo_line(self):
        self.stamp()
        self.write("todo.md", "# Needs Alex's answer\n\n## Open\n- [ ] 12/09 question\n")
        self.assertTrue(any(x.startswith("todo.md:4") for x in self.probs()))

    def test_bad_registry_tag(self):
        self.stamp()
        self.write("info/agents.md", "| Tag | Agent | Host | Added |\n|---|---|---|---|\n| Bad_Tag | A | h | 2026-01-01 |\n")
        self.assertTrue(any("bad tag" in x for x in self.probs()))

    def day(self, *lines, date="2026-12-09"):
        self.write("daily/%s.md" % date, "# %s\n\n## Summary\n\n## Log\n%s" % (date, "".join(l + "\n" for l in lines)))

    def set_adopted(self, date):
        p = self.vault / "README.md"
        p.write_text(re.sub(r"Contract adopted: \S+", "Contract adopted: " + date, p.read_text(encoding="utf-8")),
                     encoding="utf-8")

    # time order
    def test_out_of_order_is_warning(self):
        self.stamp()
        self.day("- 14:00 [muse] later; open: none", "- 09:00 [claude-code] earlier; open: none")
        probs, warns = self.check()
        self.assertEqual(probs, [])
        self.assertEqual(warns, ["warning: daily/2026-12-09.md:7: timestamp 09:00 earlier than previous 14:00"])
        self.assertEqual(vault_conform.main([str(self.vault), "--today", TODAY]), 0)
        self.assertEqual(vault_conform.main([str(self.vault), "--today", TODAY, "--strict"]), 1)

    # tags
    def test_tag_required_from_tags_in_use(self):
        self.stamp()  # empty registry
        self.day("- 09:00 [muse] a; open: none", "- 09:30 [claude-code] b; open: none", "- 10:00 untagged; open: none")
        self.assertEqual(self.probs(), ["daily/2026-12-09.md:8: tag required (2 agents write here)"])

    def test_bad_tags(self):
        self.stamp()
        self.day("- 10:00 [Bad_Tag] x; open: none", "- 10:01 [claude code] y; open: none",
                 "- 10:02 [claude-code]nospace; open: none", "- 10:03 [claude-code] ",
                 "- 10:04 [[some-project]] wiki link is text; open: none")
        probs = [p for p in self.probs() if "open:" not in p]
        self.assertEqual(len(probs), 4, probs)
        self.assertTrue(all("bad tag" in p for p in probs))

    def test_unregistered_tag_one_row_registry(self):
        self.stamp()
        self.write("info/agents.md", "| Tag | Agent | Host | Added |\n|---|---|---|---|\n| claude-code | A | h | 2026-01-01 |\n")
        self.day("- 10:00 [ghost-agent] x; open: none")
        self.assertTrue(any("[ghost-agent] is not in" in p for p in self.probs()))

    def test_registry_empty_and_dash_tag(self):
        self.stamp()
        self.write("info/agents.md", "| Tag | Agent | Host | Added |\n|---|---|---|---|\n"
                   "|  | A | h | 2026-01-01 |\n| --- | A | h | 2026-01-01 |\n")
        self.assertEqual(len([p for p in self.probs() if "bad tag" in p]), 2)

    # legacy notes
    def test_legacy_untimed_line_is_warning(self):
        self.stamp()
        self.set_adopted("2026-12-09")
        self.write("daily/2026-12-04.md", "## Log\n- [claude-code] old style\n")
        probs, warns = self.check()
        self.assertEqual(probs, [])
        self.assertEqual(len(warns), 2, warns)  # untimed line, missing Summary

    def test_untimed_line_after_adoption_fails(self):
        self.stamp()
        self.set_adopted("2026-12-01")
        self.write("daily/2026-12-04.md", "# 2026-12-04\n\n## Summary\nDone.\n\n## Log\n- [claude-code] old style\n")
        self.assertEqual(self.probs(), ["daily/2026-12-04.md:7: expected '- HH:MM [agent] text; open: ...'"])

    # log rules (contract section 3)
    def test_open_required(self):
        self.stamp()
        self.day("- 10:00 [claude-code] no open clause", "- 10:01 [claude-code] capital. Open: x",
                 "- 10:02 [claude-code] empty; open:", "- 10:03 [claude-code] fine; open: none",
                 "- 10:04 [claude-code] fine; open: who signs off?")
        probs = self.probs()
        self.assertEqual([p.split(":")[1] for p in probs], ["6", "7", "8"], probs)
        self.assertTrue(all("open:" in p for p in probs))

    def test_open_missing_in_legacy_note_is_warning(self):
        self.stamp()
        self.set_adopted("2026-12-09")
        self.write("daily/2026-12-04.md", "# 2026-12-04\n\n## Summary\nDone.\n\n## Log\n- 10:00 [claude-code] old\n")
        probs, warns = self.check()
        self.assertEqual(probs, [])
        self.assertTrue(any("open:" in w for w in warns), warns)

    def test_blank_and_non_log_lines_in_log(self):
        self.stamp()
        self.day("", "- 10:00 [claude-code] a; open: none", "some prose", "- 10:01 [claude-code] b; open: none")
        probs = self.probs()
        self.assertEqual(probs, ["daily/2026-12-09.md:6: blank line inside '## Log'",
                                 "daily/2026-12-09.md:8: only log lines belong in '## Log'"])

    def test_trailing_blank_lines_at_end_of_file_ok(self):
        self.stamp()
        self.day("- 10:00 [claude-code] a; open: none", "", "")
        self.assertEqual(self.probs(), [])

    def test_log_must_be_last_section(self):
        self.stamp()
        self.write("daily/2026-12-09.md", "# 2026-12-09\n\n## Log\n- 10:00 [claude-code] a; open: none\n"
                   "## Summary\nx\n")
        self.assertEqual(self.probs(), ["daily/2026-12-09.md:5: '## Log' must be the last section, found '## Summary' after it"])

    def test_summary_required_for_past_days(self):
        self.stamp()
        self.day("- 10:00 [claude-code] a; open: none", date="2026-12-08")
        self.write("daily/2026-12-07.md", "# 2026-12-07\n\n## Summary\n(written the next day, max 3 lines)\n\n"
                   "## Log\n- 10:00 [claude-code] a; open: none\n")
        self.write("daily/2026-12-06.md", "# 2026-12-06\n\n## Summary\nShipped x.\n\n"
                   "## Log\n- 10:00 [claude-code] a; open: none\n")
        self.day("- 10:00 [claude-code] a; open: none", date="2026-12-09")  # today: may stay empty
        self.assertEqual(sorted(self.probs()), [
            "daily/2026-12-07.md: '## Summary' not written (empty or the template placeholder)",
            "daily/2026-12-08.md: '## Summary' not written (empty or the template placeholder)"])

    def test_summary_not_required_without_log(self):
        self.stamp()
        self.day(date="2026-12-08")  # created by the rules, nothing logged that day
        self.assertEqual(self.probs(), [])

    def test_summary_outside_window_is_warning(self):
        self.stamp()
        self.set_adopted("2026-11-01")
        self.day("- 10:00 [claude-code] a; open: none", date="2026-11-24")  # 15 days back
        self.day("- 10:00 [claude-code] a; open: none", date="2026-11-25")  # 14 days back
        probs, warns = self.check()
        self.assertEqual(probs, ["daily/2026-11-25.md: '## Summary' not written (empty or the template placeholder)"])
        self.assertEqual(len(warns), 1, warns)
        self.assertIn("daily/2026-11-24.md", warns[0])

    def test_time_ahead_of_clock_in_todays_note(self):
        self.stamp()
        self.day("- 10:00 [claude-code] a; open: none", "- 23:59 [claude-code] pre-stamped; open: none")
        self.assertEqual(vault_conform.main([str(self.vault), "--today", TODAY, "--time", "17:05"]), 1)
        self.assertEqual(vault_conform.check(self.vault, today=TODAY, now_time="17:05")[0],
                         ["daily/2026-12-09.md:7: time 23:59 is later than the local clock (17:05): stamped ahead of time"])
        self.assertEqual(vault_conform.main([str(self.vault), "--today", TODAY, "--time", "23:59"]), 0)
        with self.assertRaises(SystemExit):
            vault_conform.main([str(self.vault), "--time", "17:05"])

    def test_log_line_in_future_note(self):
        self.stamp()
        self.day("- 10:00 [claude-code] a; open: none", date="2026-12-10")
        self.assertEqual(self.probs(), ["daily/2026-12-10.md:6: log line in a note dated after today (2026-12-09)"])

    def test_summary_uses_today_option(self):
        self.stamp()
        self.day("- 10:00 [claude-code] a; open: none", date="2026-12-09")
        self.assertEqual(vault_conform.main([str(self.vault), "--today", "2026-12-09"]), 0)
        self.assertEqual(vault_conform.main([str(self.vault), "--today", "2026-12-10"]), 1)
        with self.assertRaises(SystemExit):
            vault_conform.main([str(self.vault), "--today", "12/10/2026"])

    def test_readme_needs_time_zone(self):
        self.stamp()
        p = self.vault / "README.md"
        self.assertIn("- Time zone: Europe/Berlin", p.read_text(encoding="utf-8"))
        p.write_text(re.sub(r"- Time zone: .*", "- Time zone: (fill in)", p.read_text(encoding="utf-8")), encoding="utf-8")
        self.assertTrue(any("Time zone" in x for x in self.probs()))
        p.write_text(re.sub(r"- Time zone: .*\n", "", p.read_text(encoding="utf-8")), encoding="utf-8")
        self.assertTrue(any("Time zone" in x for x in self.probs()))

    def test_stamp_rejects_bad_time_zone(self):
        with self.assertRaises(SystemExit):
            stamp_scaffold.main([str(self.vault), "--owner", "Alex", "--project", "demo", "--timezone", "GMT +2"])

    # formats
    def test_daily_needs_summary(self):
        self.stamp()
        self.write("daily/2026-12-09.md", "## Log\n- 10:00 x; open: none\n")
        self.assertEqual(self.probs(), ["daily/2026-12-09.md: missing '## Summary' section"])

    def test_weekly_name(self):
        self.stamp()
        self.write("daily/weekly/week49.md", "x\n")
        self.write("daily/weekly/2026-W49.md", "x\n")
        self.assertEqual(self.probs(), ["daily/weekly/week49.md: weekly note name must be YYYY-Www.md"])

    def test_todo_sections(self):
        self.stamp()
        self.write("todo.md", "# Needs my answer\n\nRules:\n- Only the owner closes lines.\n\n## Needs my answer\n"
                   "- [ ] 2026-12-09 [claude-code] q\n")
        probs = self.probs()
        self.assertIn("todo.md: needs exactly one '## Open' section", probs)
        self.assertIn("todo.md: needs exactly one '## Done' section", probs)
        self.assertEqual(len(probs), 2, probs)  # prose bullet and other sections are not checked

    def test_todo_boxes_and_dates(self):
        self.stamp()
        self.write("todo.md", "# Needs Alex's answer\n\n## Open\n- [x] 2026-12-09 q\n- [ ] 2026-99-99 q\n\n"
                   "## Done\n- [ ] 2026-12-09 q\n- [X] 2026-12-09 q. Outcome.\n")
        probs = self.probs()
        self.assertEqual(sorted(p.split(":")[1] for p in probs), ["4", "5", "8"], probs)

    def test_reminders(self):
        self.stamp()
        self.write("reminders.md", "| Due | Reminder | Topic | Status |\n|---|---|---|---|\n"
                   "| 2026-12-10 09:00 | call | misc | open |\n| tomorrow | x | y | pending |\n")
        probs = self.probs()
        self.assertEqual(len(probs), 2, probs)
        self.assertTrue(all(p.startswith("reminders.md:4") for p in probs))

    def test_reminders_wrong_header(self):
        self.stamp()
        self.write("reminders.md", "| Due | Reminder |\n|---|---|\n| 2026-12-10 | x |\n")
        self.assertTrue(any("columns" in p for p in self.probs()))

    def test_index_lines(self):
        self.stamp()
        self.write("projects/index.md", "# Open projects\n\n- [[demo]]: a demo. Active, last active 2026-12-09. Next: x\n- garbage\n")
        self.assertEqual(self.probs(), ["projects/index.md:4: expected '- [[<p>]]: what it is. Status, "
                                        "last active YYYY-MM-DD. Next: step'"])

    def test_not_utf8(self):
        self.stamp()
        (self.vault / "todo.md").write_bytes(b"## Open\n- [ ] 2026-12-09 caf\xe9\n")
        self.assertIn("todo.md: not UTF-8", self.probs())

    # README and version
    def test_project_name_placeholder(self):
        self.stamp()
        p = self.vault / "README.md"
        p.write_text(p.read_text(encoding="utf-8").replace("project name: demo", "project name: (fill in)"), encoding="utf-8")
        self.assertTrue(any("project name" in x for x in self.probs()))

    def test_other_major_version(self):
        self.stamp()
        for rel in ("README.md", "CONTRACT.md"):
            p = self.vault / rel
            p.write_text(p.read_text(encoding="utf-8").replace(VERSION, "%d.0.0" % (MAJOR + 1)), encoding="utf-8")
        self.assertTrue(any("different major version" in x for x in self.probs()))

    def test_newer_minor_is_warning(self):
        self.stamp()
        for rel in ("README.md", "CONTRACT.md"):
            p = self.vault / rel
            p.write_text(p.read_text(encoding="utf-8").replace(VERSION, "%d.%d.0" % (MAJOR, MINOR + 1)), encoding="utf-8")
        probs, warns = self.check()
        self.assertEqual(probs, [])
        self.assertTrue(any("newer than this checker" in w for w in warns))

    def test_altered_contract_body(self):
        self.stamp()
        self.write("CONTRACT.md", "---\ncontract_version: %s\n---\nanything\n" % VERSION)
        self.assertIn("CONTRACT.md: body differs from contract %s" % VERSION, self.probs())

    def test_contract_extra_frontmatter_ok(self):
        self.stamp()
        p = self.vault / "CONTRACT.md"
        p.write_text(p.read_text(encoding="utf-8").replace("type: note\n", "type: note\npermalink: contract\n", 1),
                     encoding="utf-8")
        self.assertEqual(self.probs(), [])

    def test_two_version_lines(self):
        self.stamp()
        p = self.vault / "README.md"
        p.write_text(p.read_text(encoding="utf-8") + "\nContract version: 9.9.9\n", encoding="utf-8")
        self.assertTrue(any("more than one" in x for x in self.probs()))

    def test_checker_version_matches_contract(self):
        m = re.search(r"^contract_version:\s*(\S+)", (ROOT / "contract/CONTRACT.md").read_text(encoding="utf-8"), re.M)
        self.assertEqual(vault_conform.CHECKER_VERSION, m.group(1))

    # mail
    def test_mail_with_one_inbox_passes(self):
        self.stamp(mail=True)
        self.write("projects/shared/to-alex/2026-12-09-1015-hello.md", "hi\n")
        self.assertEqual(self.probs(mail=True), [])

    def test_mail_bad_note_name(self):
        self.stamp(mail=True)
        self.write("projects/shared/to-alex/hello.md", "hi\n")
        self.assertEqual(len(self.probs(mail=True)), 1)

    def test_mail_archive_passes(self):
        self.stamp(mail=True)
        self.write("projects/shared/alex/mail-archive/2026-12-09-1015-robin-hello.md", "hi\n")
        self.write("projects/shared/alex/notes.md", "free name outside the archive\n")
        self.assertEqual(self.probs(mail=True), [])

    def test_mail_archive_bad_name(self):
        self.stamp(mail=True)
        self.write("projects/shared/alex/mail-archive/hello.md", "hi\n")
        probs = self.probs(mail=True)
        self.assertEqual(len(probs), 1)
        self.assertIn("mail-archive/hello.md", probs[0])

    def test_mail_archive_subfolder_fails(self):
        self.stamp(mail=True)
        self.write("projects/shared/alex/mail-archive/2026/12/2026-12-09-1015-robin-hello.md", "hi\n")
        self.assertEqual(len(self.probs(mail=True)), 1)

    def hub(self, now, name="demo-app", last_active="2026-12-08"):
        self.write("projects/index.md", "# Open projects\n\n- [[%s]]: an app. Active, last active %s. Next: ship\n"
                   % (name, last_active))
        self.write("projects/%s/%s.md" % (name, name), "# %s\n\nAn app.\n\n## Now\n%s\n## Notes\n- 2026-12-09 later note\n"
                   % (name, now))

    def hub_warns(self):
        return [w for w in self.warns() if "Status" in w or "last active" in w]

    def test_hub_current_passes(self):
        self.stamp()
        self.hub("- Status (2026-12-08): works, see [[demo-notes#build]]\n- Next: ship 2026-12-20\n")
        self.assertEqual(self.hub_warns(), [])
        self.assertEqual(self.probs(), [])

    def test_hub_two_status_lines_warns(self):
        self.stamp()
        self.hub("- Status (2026-12-05): old\n- Status (2026-12-08): new\n- Next: ship\n")
        w = self.hub_warns()
        self.assertEqual(len(w), 1)
        self.assertIn("2 'Status (' lines", w[0])
        self.assertEqual(self.probs(), [])

    def test_hub_date_after_status_warns(self):
        self.stamp()
        self.hub("- Status (2026-12-05): old\n- 2026-12-08: something happened\n- Next: ship\n")
        w = self.hub_warns()
        self.assertEqual(len(w), 1)
        self.assertIn("dated 2026-12-08, later than its Status date 2026-12-05", w[0])

    def test_hub_index_last_active_stale_warns(self):
        self.stamp()
        self.hub("- Status (2026-12-08): works\n- Next: ship\n", last_active="2026-12-01")
        w = self.hub_warns()
        self.assertEqual(len(w), 1)
        self.assertIn("demo-app last active 2026-12-01, earlier than its hub's Status date 2026-12-08", w[0])

    def test_hub_dates_inside_text_and_status_suffix_ok(self):
        self.stamp()
        self.hub("- Status (2026-12-01, paused): clean (checked 2026-12-08)\n- Next: ship\n", last_active="2026-12-01")
        self.assertEqual(self.hub_warns(), [])

    def test_hub_future_dates_and_shared_ignored(self):
        self.stamp()
        self.hub("- Status (2026-12-08): works\n- Next: release on 2026-12-30\n- 2026-12-05: older dated line\n")
        self.write("projects/shared/shared.md", "# Shared\n\n## Now\n- Status (2026-01-01): a\n- Status (2026-01-02): b\n")
        self.assertEqual(self.hub_warns(), [])

    def test_scaffold_matches_contract_version(self):
        m = re.search(r"^contract_version:\s*(\S+)", (ROOT / "contract/CONTRACT.md").read_text(encoding="utf-8"), re.M)
        self.assertIn("Contract version: %s" % m.group(1),
                      (ROOT / "scaffold/core/README.md").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
