#!/usr/bin/env python3
"""Check a vault directory against the vault contract.

Usage: python3 tools/vault_conform.py <vault_dir> [--mail] [--strict] [--today YYYY-MM-DD [--time HH:MM]]
One line per finding. Problems make the exit code 1. Warnings (lines starting
with 'warning:') are printed but leave the exit code at 0, unless --strict.
What is checked: CONTRACT.md section 8.
"""
import argparse
import datetime
import re
import sys
from pathlib import Path

# Contract version whose rules this checker implements.
CHECKER_VERSION = "1.2.0"
CONTRACT_SOURCE = Path(__file__).resolve().parent.parent / "contract" / "CONTRACT.md"

SEMVER = r"\d+\.\d+\.\d+"
TAG = r"[a-z0-9]+(?:-[a-z0-9]+)*"
TAG_RE = re.compile(r"^%s$" % TAG)
TIME = r"(?:[01]\d|2[0-3]):[0-5]\d"
LOG_RE = re.compile(r"^- (%s) (\S.*)$" % TIME)
OPEN_RE = re.compile(r"; open: \S")
TIMEZONE_RE = re.compile(r"^[A-Za-z][A-Za-z0-9_+-]*(?:/[A-Za-z0-9_+-]+)*$")
SUMMARY_PLACEHOLDER = "(written the next day, max 3 lines)"
TODO_RE = re.compile(r"^- \[([ xX])\] (\d{4}-\d{2}-\d{2}) (\S.*)$")
TAGGED_RE = re.compile(r"^\[(%s)\] \S" % TAG)
DAILY_RE = re.compile(r"^(\d{4}-\d{2}-\d{2})\.md$")
WEEKLY_RE = re.compile(r"^\d{4}-W(?:0[1-9]|[1-4]\d|5[0-3])\.md$")
MAIL_NOTE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}-(?:[01]\d|2[0-3])[0-5]\d-\S+\.md$")
DUE_RE = re.compile(r"^(\d{4}-\d{2}-\d{2})(?: %s)?$" % TIME)
INDEX_RE = re.compile(r"^- \[\[[^\]]+\]\]: \S.*$")
SEPARATOR_CELL_RE = re.compile(r"^:?-+:?$")
INDEX_HUB_RE = re.compile(r"^- \[\[([^\]|#]+)[^\]]*\]\]:.*\blast active (\d{4}-\d{2}-\d{2})")
STATUS_RE = re.compile(r"^- Status \((\d{4}-\d{2}-\d{2})[^)]*\)")
DATED_LINE_RE = re.compile(r"^- (?:On )?(\d{4}-\d{2}-\d{2})(?!\d)")

SUMMARY_WINDOW_DAYS = 14  # CONTRACT.md section 4, step 8: roll-ups cover the last 14 days

REQUIRED = [
    "README.md", "CONTRACT.md", "reminders.md", "todo.md",
    "projects/index.md", "templates/daily.md", "info/agents.md",
]


def valid_date(s):
    try:
        datetime.date.fromisoformat(s)
        return True
    except ValueError:
        return False


class Report:
    def __init__(self):
        self.problems = []
        self.warnings = []

    def problem(self, msg):
        self.problems.append(msg)

    def warn(self, msg):
        self.warnings.append(msg)


def read(path, rel, report):
    """Return the text of a file, or None (and a problem) if it is not UTF-8."""
    try:
        return path.read_text(encoding="utf-8-sig")
    except UnicodeDecodeError:
        report.problem("%s: not UTF-8" % rel)
        return None


def split_frontmatter(text):
    """Return (frontmatter or None, body)."""
    m = re.match(r"^---\r?\n(.*?)\r?\n---\r?\n", text, re.S)
    if not m:
        return None, text
    return m.group(1), text[m.end():]


def frontmatter_version(text):
    fm, _ = split_frontmatter(text)
    if fm is None:
        return None
    for line in fm.splitlines():
        km = re.match(r"^contract_version:\s*['\"]?(%s)['\"]?\s*$" % SEMVER, line)
        if km:
            return km.group(1)
    return None


def normalized_body(text):
    _, body = split_frontmatter(text)
    return "\n".join(line.rstrip() for line in body.strip().splitlines())


def parse_table(text, rel, header, report):
    """Parse the first markdown table in text. Return [(line_no, cells)] of data rows.

    Reports a wrong header, a missing or bad separator row and wrong column counts.
    """
    rows = []
    state = "before"  # before -> separator -> rows
    for n, line in enumerate(text.splitlines(), 1):
        if not line.startswith("|"):
            if state == "rows":
                break  # the table ended
            continue
        stripped = line.strip()
        cells = [c.strip() for c in stripped.strip("|").split("|")] if stripped.endswith("|") else None
        if cells is None or len(cells) != len(header):
            report.problem("%s:%d: table row must have %d columns" % (rel, n, len(header)))
            if state == "before":
                state = "separator"
            continue
        if state == "before":
            if [c.lower() for c in cells] != [h.lower() for h in header]:
                report.problem("%s:%d: header must be %s" % (rel, n, " | ".join(header)))
            state = "separator"
        elif state == "separator":
            if not all(SEPARATOR_CELL_RE.match(c) for c in cells):
                report.problem("%s:%d: separator row expected after the header" % (rel, n))
            state = "rows"
        else:
            rows.append((n, cells))
    if state == "before":
        report.problem("%s: no table" % rel)
    elif state == "separator":
        report.problem("%s: table has no separator row" % rel)
    return rows


def registry_tags(text, report):
    """Return the list of tags in info/agents.md; report malformed rows."""
    rel = "info/agents.md"
    tags = []
    for n, (tag, agent, host, added) in parse_table(text, rel, ["Tag", "Agent", "Host", "Added"], report):
        if not TAG_RE.match(tag):
            report.problem("%s:%d: bad tag %r (lowercase letters, digits, hyphens)" % (rel, n, tag))
        elif tag in tags:
            report.problem("%s:%d: duplicate tag %r" % (rel, n, tag))
        else:
            tags.append(tag)
        if not agent or not host:
            report.problem("%s:%d: agent and host must not be empty" % (rel, n))
        if not (re.match(r"^\d{4}-\d{2}-\d{2}$", added) and valid_date(added)):
            report.problem("%s:%d: Added must be a date YYYY-MM-DD" % (rel, n))
    return tags


def split_tag(text):
    """Split the text after the time or date into (tag, error).

    tag is None for an untagged line. error is set for a malformed tag.
    A wiki link '[[...]]' is text, not a tag.
    """
    if not text.startswith("[") or text.startswith("[["):
        return None, None
    m = TAGGED_RE.match(text)
    if not m:
        return None, "bad tag: expected '[agent] text' with a lowercase tag and one space"
    return m.group(1), None


def check_readme(vault, report):
    """Check README lines; return (version, adopted date or None)."""
    text = read(vault / "README.md", "README.md", report)
    if text is None:
        return None, None
    versions = re.findall(r"^Contract version:\s*(\S+)\s*$", text, re.M)
    version = None
    if not versions:
        report.problem("README.md: needs a line 'Contract version: X.Y.Z'")
    elif len(versions) > 1:
        report.problem("README.md: more than one 'Contract version:' line")
    elif not re.match(r"^%s$" % SEMVER, versions[0]):
        report.problem("README.md: contract version must be X.Y.Z, got %r" % versions[0])
    else:
        version = versions[0]
    adopted = None
    dates = re.findall(r"^Contract adopted:\s*(\S+)\s*$", text, re.M)
    if len(dates) != 1 or not (re.match(r"^\d{4}-\d{2}-\d{2}$", dates[0]) and valid_date(dates[0])):
        report.problem("README.md: needs exactly one line 'Contract adopted: YYYY-MM-DD'")
    else:
        adopted = dates[0]
    m = re.search(r"^- Basic Memory project name:\s*(.*?)\s*$", text, re.M)
    if not m or not m.group(1) or m.group(1) == "(fill in)":
        report.problem("README.md: needs a line '- Basic Memory project name: <name>'")
    m = re.search(r"^- Time zone:[ \t]*(\S*)", text, re.M)
    if not m or not TIMEZONE_RE.match(m.group(1)):
        report.problem("README.md: needs a line '- Time zone: <IANA zone, e.g. Europe/Berlin>'")
    return version, adopted


def check_version(vault, readme_version, report):
    text = read(vault / "CONTRACT.md", "CONTRACT.md", report)
    if text is None:
        return
    version = frontmatter_version(text)
    if version is None:
        report.problem("CONTRACT.md: frontmatter needs contract_version: X.Y.Z")
        return
    if readme_version and readme_version != version:
        report.problem("README.md: names contract version %s but CONTRACT.md is %s" % (readme_version, version))
    major, minor = [int(x) for x in version.split(".")[:2]]
    c_major, c_minor = [int(x) for x in CHECKER_VERSION.split(".")[:2]]
    if major != c_major:
        report.problem("CONTRACT.md: version %s has a different major version than this checker (%s)"
                       % (version, CHECKER_VERSION))
    elif minor > c_minor:
        report.warn("CONTRACT.md: version %s is newer than this checker; checked with rules for %s"
                    % (version, CHECKER_VERSION))
    if version == CHECKER_VERSION and CONTRACT_SOURCE.is_file():
        source = CONTRACT_SOURCE.read_text(encoding="utf-8-sig")
        if frontmatter_version(source) == version and normalized_body(text) != normalized_body(source):
            report.problem("CONTRACT.md: body differs from contract %s" % version)


def check_todo(text, report, tag_lines):
    sections = {}
    section = None
    for n, line in enumerate(text.splitlines(), 1):
        if line.startswith("## "):
            section = line[3:].strip()
            sections[section] = sections.get(section, 0) + 1
            continue
        if line.startswith("# "):
            section = None
            continue
        if section not in ("Open", "Done") or not line.startswith("- "):
            continue
        where = "todo.md:%d" % n
        m = TODO_RE.match(line)
        if not m or not valid_date(m.group(2)):
            report.problem("%s: expected '- [ ] YYYY-MM-DD [agent] question'" % where)
            continue
        box = m.group(1).lower()
        if section == "Open" and box != " ":
            report.problem("%s: lines under '## Open' use '[ ]'" % where)
        if section == "Done" and box != "x":
            report.problem("%s: lines under '## Done' use '[x]'" % where)
        tag, err = split_tag(m.group(3))
        if err:
            report.problem("%s: %s" % (where, err))
        else:
            tag_lines.append((where, tag, False))
    for h in ("Open", "Done"):
        if sections.get(h, 0) != 1:
            report.problem("todo.md: needs exactly one '## %s' section" % h)


def check_daily(path, rel, date, adopted, today, now_time, report, tag_lines):
    """Check one daily note. Notes before the adoption date are legacy: warnings only.

    now_time (HH:MM or None) is the local time when date == today; a later log time
    in today's note was stamped ahead of the clock.
    """
    text = read(path, rel, report)
    if text is None:
        return
    legacy = adopted is not None and date < adopted
    flag = report.warn if legacy else report.problem
    prefix = "warning: " if legacy else ""
    headings = set()
    section = None
    log_seen = False
    summary_lines = []
    last_time = None
    log_lines = 0
    lines = text.splitlines()
    while lines and not lines[-1].strip():
        lines.pop()  # blank lines at the very end of the file are not inside the log
    for n, line in enumerate(lines, 1):
        where = "%s:%d" % (rel, n)
        if line.startswith("## "):
            section = line.strip()
            headings.add(section)
            if log_seen:
                flag("%s%s: '## Log' must be the last section, found '%s' after it" % (prefix, where, section))
            log_seen = log_seen or section == "## Log"
            continue
        if section == "## Summary":
            if line.strip() and line.strip() != SUMMARY_PLACEHOLDER:
                summary_lines.append(line)
            continue
        if section != "## Log":
            continue
        if not line.strip():
            flag("%s%s: blank line inside '## Log'" % (prefix, where))
            continue
        if not line.startswith("- "):
            flag("%s%s: only log lines belong in '## Log'" % (prefix, where))
            continue
        m = LOG_RE.match(line)
        if not m:
            flag("%s%s: expected '- HH:MM [agent] text; open: ...'" % (prefix, where))
            continue
        time, rest = m.groups()
        log_lines += 1
        if date > today:
            flag("%s%s: log line in a note dated after today (%s)" % (prefix, where, today))
        elif date == today and now_time is not None and time > now_time:
            flag("%s%s: time %s is later than the local clock (%s): stamped ahead of time"
                 % (prefix, where, time, now_time))
        if last_time is not None and time < last_time:
            report.warn("warning: %s: timestamp %s earlier than previous %s" % (where, time, last_time))
        last_time = time
        if not OPEN_RE.search(rest):
            flag("%s%s: missing '; open: ...' (write '; open: none' when nothing is open)" % (prefix, where))
        tag, err = split_tag(rest)
        if err:
            flag("%s%s: %s" % (prefix, where, err))
        else:
            tag_lines.append((where, tag, legacy))
    for h in ("## Summary", "## Log"):
        if h not in headings:
            flag("%s%s: missing '%s' section" % (prefix, rel, h))
    # The roll-up writes a Summary for each day in the last 14 days that has a log.
    if "## Summary" in headings and date < today and log_lines and not summary_lines:
        window_start = (datetime.date.fromisoformat(today)
                        - datetime.timedelta(days=SUMMARY_WINDOW_DAYS)).isoformat()
        msg = "%s: '## Summary' not written (empty or the template placeholder)" % rel
        if legacy:
            report.warn("warning: " + msg)
        elif date < window_start:
            report.warn("warning: %s (older than %d days, outside the roll-up)" % (msg, SUMMARY_WINDOW_DAYS))
        else:
            report.problem(msg)


def check_reminders(text, report):
    rel = "reminders.md"
    for n, (due, reminder, topic, status) in parse_table(text, rel, ["Due", "Reminder", "Topic", "Status"], report):
        m = DUE_RE.match(due)
        if not m or not valid_date(m.group(1)):
            report.problem("%s:%d: Due must be YYYY-MM-DD, optionally followed by HH:MM" % (rel, n))
        if status not in ("open", "done"):
            report.problem("%s:%d: Status must be 'open' or 'done'" % (rel, n))
        if not reminder:
            report.problem("%s:%d: Reminder must not be empty" % (rel, n))


def check_hubs(vault, index_text, today, report):
    """Warnings for project hubs (CONTRACT.md section 3, Project hub): more than one
    Status line in '## Now', a '## Now' line that starts with a date later than the
    Status date (a dated paragraph added instead of a rewrite), and an index
    'last active' earlier than the hub's Status date.
    """
    last_active = {}
    for line in (index_text or "").splitlines():
        m = INDEX_HUB_RE.match(line)
        if m and valid_date(m.group(2)):
            last_active[m.group(1).strip().split("/")[-1]] = m.group(2)
    projects = vault / "projects"
    if not projects.is_dir():
        return
    for folder in sorted(p for p in projects.iterdir() if p.is_dir() and p.name != "shared"):
        hub = folder / ("%s.md" % folder.name)
        if not hub.is_file():
            continue
        rel = "projects/%s/%s.md" % (folder.name, folder.name)
        text = read(hub, rel, report)
        if text is None:
            continue
        in_now = False
        statuses = []  # (line number, date)
        dated = []  # (line number, date) of lines that start with a date
        for n, line in enumerate(text.splitlines(), 1):
            if line.startswith("#"):
                in_now = line.strip() == "## Now"
                continue
            if not in_now:
                continue
            m = STATUS_RE.match(line)
            if m and valid_date(m.group(1)):
                statuses.append((n, m.group(1)))
            m = DATED_LINE_RE.match(line)
            if m and valid_date(m.group(1)):
                dated.append((n, m.group(1)))
        if len(statuses) > 1:
            report.warn("warning: %s: %d 'Status (' lines in '## Now' (lines %s); keep one and rewrite it"
                        % (rel, len(statuses), ", ".join(str(n) for n, _ in statuses)))
        if not statuses:
            continue
        status = max(d for _, d in statuses)
        for n, d in dated:
            if d > status:
                report.warn("warning: %s:%d: '## Now' line dated %s, later than its Status date %s; "
                            "rewrite the Status line instead" % (rel, n, d, status))
        active = last_active.get(folder.name)
        if active and active < status:
            report.warn("warning: projects/index.md: %s last active %s, earlier than its hub's Status date %s"
                        % (folder.name, active, status))


def check(vault, mail=False, today=None, now_time=None):
    """Return (problems, warnings).

    today (YYYY-MM-DD) and now_time (HH:MM) default to this machine's local clock; when
    today is given, now_time is used only if given too.
    """
    vault = Path(vault)
    if today is None:
        now = datetime.datetime.now()
        today, now_time = now.date().isoformat(), now.strftime("%H:%M")
    report = Report()
    if not vault.is_dir():
        return ["%s: not a directory" % vault], []

    for rel in REQUIRED:
        if not (vault / rel).is_file():
            report.problem("%s: required file missing" % rel)

    readme_version, adopted = None, None
    if (vault / "README.md").is_file():
        readme_version, adopted = check_readme(vault, report)
    if (vault / "CONTRACT.md").is_file():
        check_version(vault, readme_version, report)

    tags = []
    if (vault / "info/agents.md").is_file():
        text = read(vault / "info/agents.md", "info/agents.md", report)
        if text is not None:
            tags = registry_tags(text, report)

    # (where, tag or None, legacy) for every log and todo line
    tag_lines = []

    if (vault / "todo.md").is_file():
        text = read(vault / "todo.md", "todo.md", report)
        if text is not None:
            check_todo(text, report, tag_lines)

    if (vault / "reminders.md").is_file():
        text = read(vault / "reminders.md", "reminders.md", report)
        if text is not None:
            check_reminders(text, report)

    index_text = None
    if (vault / "projects/index.md").is_file():
        text = index_text = read(vault / "projects/index.md", "projects/index.md", report)
        if text is not None:
            for n, line in enumerate(text.splitlines(), 1):
                if line.startswith("- ") and not INDEX_RE.match(line):
                    report.problem("projects/index.md:%d: expected '- [[<p>]]: what it is. Status, "
                                   "last active YYYY-MM-DD. Next: step'" % n)

    check_hubs(vault, index_text, today, report)

    daily = vault / "daily"
    if daily.is_dir():
        for f in sorted(daily.iterdir()):
            if not f.is_file() or f.suffix != ".md":
                continue
            rel = "daily/%s" % f.name
            m = DAILY_RE.match(f.name)
            if not m or not valid_date(m.group(1)):
                report.problem("%s: daily note name must be YYYY-MM-DD.md" % rel)
                continue
            check_daily(f, rel, m.group(1), adopted, today, now_time, report, tag_lines)
        weekly = daily / "weekly"
        if weekly.is_dir():
            for f in sorted(weekly.iterdir()):
                if f.is_file() and f.suffix == ".md" and not WEEKLY_RE.match(f.name):
                    report.problem("daily/weekly/%s: weekly note name must be YYYY-Www.md" % f.name)

    # Tags: required once two or more agents write (registry rows plus tags in use).
    writers = set(tags) | {tag for _, tag, _ in tag_lines if tag}
    for where, tag, legacy in tag_lines:
        if tag is None:
            if len(writers) >= 2:
                msg = "%s: tag required (%d agents write here)" % (where, len(writers))
                if legacy:
                    report.warn("warning: " + msg)
                else:
                    report.problem(msg)
        elif tags and tag not in tags:
            msg = "%s: tag [%s] is not in info/agents.md" % (where, tag)
            if legacy:
                report.warn("warning: " + msg)
            else:
                report.problem(msg)

    if (vault / "templates/daily.md").is_file():
        t = read(vault / "templates/daily.md", "templates/daily.md", report)
        if t is not None:
            for h in ("## Summary", "## Log"):
                if not re.search(r"^%s\s*$" % re.escape(h), t, re.M):
                    report.problem("templates/daily.md: missing '%s'" % h)

    if mail:
        shared = vault / "projects/shared"
        if not (shared / "shared.md").is_file():
            report.problem("projects/shared/shared.md: required file missing (mail module)")
        if shared.is_dir():
            for inbox in sorted(p for p in shared.glob("to-*") if p.is_dir()):
                for f in sorted(inbox.iterdir()):
                    if f.is_file() and f.suffix == ".md" and not MAIL_NOTE_RE.match(f.name):
                        report.problem("projects/shared/%s/%s: mail note name must be "
                                       "YYYY-MM-DD-HHMM-subject.md" % (inbox.name, f.name))
            for archive in sorted(p for p in shared.glob("*/mail-archive") if p.is_dir()):
                rel = "projects/shared/%s/mail-archive" % archive.parent.name
                for f in sorted(archive.iterdir()):
                    if f.is_dir():
                        report.problem("%s/%s/: archived mail goes directly in mail-archive/, "
                                       "not in a subfolder" % (rel, f.name))
                    elif f.suffix == ".md" and not MAIL_NOTE_RE.match(f.name):
                        report.problem("%s/%s: archived mail keeps its name, "
                                       "YYYY-MM-DD-HHMM-subject.md" % (rel, f.name))

    return report.problems, report.warnings


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("vault_dir")
    ap.add_argument("--mail", action="store_true", help="also check the mail module")
    ap.add_argument("--strict", action="store_true", help="treat warnings as failures")
    ap.add_argument("--today", help="date to treat as today, YYYY-MM-DD (default: the local date)")
    ap.add_argument("--time", help="with --today: local time to treat as now, HH:MM")
    args = ap.parse_args(argv)
    if args.today is not None and not (re.match(r"^\d{4}-\d{2}-\d{2}$", args.today) and valid_date(args.today)):
        ap.error("--today must be YYYY-MM-DD")
    if args.time is not None and (args.today is None or not re.match(r"^%s$" % TIME, args.time)):
        ap.error("--time needs --today and must be HH:MM")
    problems, warnings = check(args.vault_dir, args.mail, args.today, args.time)
    for p in problems + warnings:
        print(p)
    return 1 if problems or (args.strict and warnings) else 0


if __name__ == "__main__":
    sys.exit(main())
