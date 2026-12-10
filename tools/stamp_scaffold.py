#!/usr/bin/env python3
"""Stamp the vault scaffold into an empty directory.

Usage: python3 tools/stamp_scaffold.py <out_dir> --owner NAME --project NAME --timezone ZONE [--mail --other NAME]

Copies scaffold/core (and scaffold/mail with --mail) plus contract/CONTRACT.md.
Tokens: {{OWNER}}/{{OTHER}} (names as given), {{owner}}/{{other}} (lowercase,
used for folder names), {{PROJECT}}, {{MAIL}} (on/off), {{TIMEZONE}} (the owner's
IANA time zone), {{DATE}} (today, the contract adoption date). .gitkeep files are not copied: they only keep empty
folders in git.
"""
import argparse
import datetime
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NAME_RE = re.compile(r"^[A-Za-z][A-Za-z0-9-]*$")
TIMEZONE_RE = re.compile(r"^[A-Za-z][A-Za-z0-9_+-]*(?:/[A-Za-z0-9_+-]+)*$")


def stamp_tree(src, out, tokens):
    for path in sorted(src.rglob("*")):
        if path.name == ".gitkeep":
            continue
        rel = str(path.relative_to(src))
        for token, value in tokens.items():
            rel = rel.replace(token, value)
        dest = out / rel
        if path.is_dir():
            dest.mkdir(parents=True, exist_ok=True)
            continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        if path.suffix == ".md":
            text = path.read_text(encoding="utf-8")
            for token, value in tokens.items():
                text = text.replace(token, value)
            dest.write_text(text, encoding="utf-8", newline="\n")
        else:
            shutil.copyfile(path, dest)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("out_dir")
    ap.add_argument("--owner", required=True)
    ap.add_argument("--project", required=True, help="Basic Memory project name")
    ap.add_argument("--timezone", required=True, help="owner's IANA time zone, e.g. Europe/Berlin")
    ap.add_argument("--mail", action="store_true")
    ap.add_argument("--other")
    args = ap.parse_args(argv)

    if args.mail and not args.other:
        ap.error("--mail needs --other NAME")
    if args.other and not args.mail:
        ap.error("--other only makes sense with --mail")
    names = [args.owner] + ([args.other] if args.other else [])
    for n in names:
        if not NAME_RE.match(n):
            ap.error("names must be letters, digits and hyphens, starting with a letter: %r" % n)
    if not args.project.strip():
        ap.error("--project must not be empty")
    if not TIMEZONE_RE.match(args.timezone):
        ap.error("--timezone must be an IANA zone name such as Europe/Berlin: %r" % args.timezone)
    if args.mail and args.owner.lower() == args.other.lower():
        ap.error("--owner and --other must differ")

    out = Path(args.out_dir)
    if out.exists() and (not out.is_dir() or any(out.iterdir())):
        print("refusing to write into non-empty path: %s" % out, file=sys.stderr)
        return 1
    out.mkdir(parents=True, exist_ok=True)

    tokens = {
        "{{OWNER}}": args.owner,
        "{{owner}}": args.owner.lower(),
        "{{PROJECT}}": args.project,
        "{{MAIL}}": "on" if args.mail else "off",
        "{{TIMEZONE}}": args.timezone,
        "{{DATE}}": datetime.date.today().isoformat(),
    }
    if args.mail:
        tokens["{{OTHER}}"] = args.other
        tokens["{{other}}"] = args.other.lower()
    stamp_tree(ROOT / "scaffold" / "core", out, tokens)
    if args.mail:
        stamp_tree(ROOT / "scaffold" / "mail", out, tokens)
    contract = (ROOT / "contract" / "CONTRACT.md").read_text(encoding="utf-8")
    (out / "CONTRACT.md").write_text(contract, encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
