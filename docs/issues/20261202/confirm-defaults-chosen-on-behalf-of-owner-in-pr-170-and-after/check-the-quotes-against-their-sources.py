#!/usr/bin/env python3
"""Checks that every quote behind the ledger is where its source says, and exits 1 if one is not.

The ledger's "選ばなかった案", "誰が決めたか" and some of its "補足" were written from quotes
of issue bodies and of documents. quotes-behind-the-alternatives-and-the-deciders.json keeps
each quote with the row it supports and its source: `path:line`, or the URL of an issue.

A quote of a file must begin on the line named. A quote of an issue must be in the body of
the issue, which this script reads with `gh api`: it needs the network. Every line of a file
that the ledger cites ("`path` の N 行目") must have a quote here.

Run it from the root of the repository:
  python3 docs/issues/20261202/confirm-defaults-chosen-on-behalf-of-owner-in-pr-170-and-after/check-the-quotes-against-their-sources.py
"""
import json
import pathlib
import re
import subprocess
import sys

quotes = json.loads((pathlib.Path(__file__).parent / "quotes-behind-the-alternatives-and-the-deciders.json").read_text(encoding="utf-8"))
body_of_issue = {}
missing = 0
for entry in quotes:
    issue = re.search(r"github\.com/[^/]+/[^/]+/issues/(\d+)$", entry["source"])
    if issue:
        number = issue.group(1)
        if number not in body_of_issue:
            body_of_issue[number] = subprocess.run(
                ["gh", "api", f"repos/seiei-sogen/zustral-beta/issues/{number}", "--jq", ".body"], capture_output=True, text=True, check=True
            ).stdout
        text = body_of_issue[number]
    else:
        path, line = entry["source"].rsplit(":", 1)
        text = pathlib.Path(path).read_text(encoding="utf-8").split("\n")[int(line) - 1]
    if entry["quote"] not in text:
        missing += 1
        print(f"NOT FOUND {entry['row']} {entry['supports']} {entry['source']}: {entry['quote']}")
ledger = (pathlib.Path(__file__).parent / "ledger-of-defaults-chosen-on-behalf-of-owner.adoc").read_text(encoding="utf-8")
quoted = {entry["source"] for entry in quotes}
for path, line in sorted(set(re.findall(r"`([^`]+)` の (\d+) 行目", ledger))):
    if f"{path}:{line}" not in quoted:
        missing += 1
        print(f"NO QUOTE for the line the ledger cites: {path}:{line}")
print(f"{len(quotes)} quotes, {missing} not found")
sys.exit(1 if missing else 0)
