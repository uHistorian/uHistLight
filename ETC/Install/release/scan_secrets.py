#!/usr/bin/env python3
"""scan_secrets.py - Look for secrets in a folder before it is published.

Usage: scan_secrets.py FOLDER [--allow FILE]

Prints one line per finding: file, line, kind, and an identifier. The value itself
is NEVER printed. A finding that was checked by a person and is not a secret is
silenced by adding its identifier to the allow file (one per line, # for comments).
The identifier depends on the text of the line: if the line changes, it is reported again.

Exit status: 0 nothing found, 1 findings, 2 wrong usage.

This is a safety net, not a proof: it cannot recognise every secret.

Modified by     Date         Comments
M. Daigle       26DEC2026    First version.
"""
import argparse
import hashlib
import os
import re
import sys

NAME = r"[\w.\-\[\]'\"]*(?:passw(?:or)?d|passwd|pwd|secret|api_?key|token|appid)[\w\]'\"]*"
RULES = [
    ("private-key", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----()")),
    ("token", re.compile(r"\b(eyJ[\w-]{10,}\.[\w-]{10,}\.[\w-]{10,}|gh[pousr]_\w{30,}|github_pat_\w{30,}"
                         r"|AKIA[0-9A-Z]{16}|AIza[\w-]{35}|sk-[\w-]{20,}|xox[abpr]-[\w-]{10,})")),
    ("password", re.compile(NAME + r"\s*(?::=|=>|[:=])\s*[NnbrfuBRFU]?(?:'([^'\s]{4,})'|\"([^\"\s]{4,})\")", re.I)),
    ("password", re.compile(r"^\s*(?:export\s+)?\w*(?:PASSWORD|PASSWD|PWD|SECRET|API_?KEY|TOKEN)=([^\s'\"$;&|)]{4,})")),
    ("connection-string", re.compile(r"\b(?:pwd|password)\s*=\s*([^;'\"\s{}%$<+)]{4,})\s*;", re.I)),
    ("url-password", re.compile(r"\b[a-z][a-z0-9+.-]*://[^/\s:@'\"]+:([^@\s/'\"${<%]{3,})@", re.I)),
    ("api-key", re.compile(r"(?:key|appid).{0,40}?\b([0-9a-f]{32})\b", re.I)),
    ("gmail-app-password", re.compile(r"['\"]([a-z]{4} [a-z]{4} [a-z]{4} [a-z]{4})['\"]")),
]
# Names of variables, forms and columns, paths and placeholders: not values.
NOT_A_VALUE = re.compile(r"[<>$%{}*]|^/|^\.|^(?:x+|\.+|-+)$|passw|secret|token|change.?me|example|your|^(?:none|null|true|false|text|string|nvarchar|varchar)", re.I)

BAD_FILES = re.compile(r"(?:\.(?:key|pem|p12|pfx|crt|cer|mobileprovision|bak|sqlite3|kdbx)|(?:^|/)(?:jwt_secret|django_secret_key"
                       r"|uhdb_\w+|id_(?:rsa|ed25519|ecdsa)|\.env|\.netrc|\.git-credentials))$", re.I)
BAD_DIRS = {"venv", ".venv", "__pycache__", ".git", ".claude", ".vscode-server"}


def finding_id(path, kind, line):
    return hashlib.sha256(f"{path}\0{kind}\0{line.strip()}".encode()).hexdigest()[:16]


def scan(root):
    for folder, dirs, files in os.walk(root):
        dirs.sort()
        for d in [d for d in dirs if d in BAD_DIRS]:
            path = os.path.relpath(os.path.join(folder, d), root)
            yield path, 0, "folder-not-for-release", finding_id(path, "folder", "")
            dirs.remove(d)
        for name in sorted(files):
            full = os.path.join(folder, name)
            path = os.path.relpath(full, root)
            if BAD_FILES.search(path):
                yield path, 0, "file-not-for-release", finding_id(path, "file", "")
            if os.path.islink(full):
                continue
            with open(full, "rb") as f:
                data = f.read()
            if data[:2] in (b"\xff\xfe", b"\xfe\xff"):
                text = data.decode("utf-16", "replace")      # SQL files saved by SSMS
            elif b"\0" in data[:8192]:
                continue
            else:
                text = data.decode("utf-8", "replace")
            for number, line in enumerate(text.splitlines(), 1):
                seen = set()
                for kind, rule in RULES:
                    for match in rule.finditer(line):
                        value = next((g for g in match.groups() if g), "")
                        if kind in ("password", "connection-string", "url-password") and NOT_A_VALUE.search(value):
                            continue
                        if kind not in seen:
                            seen.add(kind)
                            yield path, number, kind, finding_id(path, kind, line)


def main():
    parser = argparse.ArgumentParser(add_help=True)
    parser.add_argument("folder")
    parser.add_argument("--allow")
    args = parser.parse_args()
    if not os.path.isdir(args.folder):
        print(f"Not a folder: {args.folder}", file=sys.stderr)
        return 2
    allowed = set()
    if args.allow and os.path.exists(args.allow):
        with open(args.allow, encoding="utf-8") as f:
            allowed = {line.split("#")[0].strip() for line in f} - {""}
    count = skipped = 0
    for path, number, kind, ident in scan(args.folder):
        if ident in allowed:
            skipped += 1
            continue
        count += 1
        print(f"  {ident}  {path}{':' + str(number) if number else ''}  [{kind}]")
    print(f"  {count} finding(s), {skipped} already checked and allowed")
    return 1 if count else 0


if __name__ == "__main__":
    sys.exit(main())
