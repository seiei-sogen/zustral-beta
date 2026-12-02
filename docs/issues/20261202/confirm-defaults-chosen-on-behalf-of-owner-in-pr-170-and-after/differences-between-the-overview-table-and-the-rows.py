#!/usr/bin/env python3
"""Prints every difference between the overview table of the ledger and its rows, and exits 1 if there is one.

The overview table, and the sentence of totals under it, repeat what the section of each row
says: who decided, and the strongest kind of evidence. The owner reads the table, so a
table that disagrees with the rows would mislead.

  differences-between-the-overview-table-and-the-rows.py LEDGER
"""
import collections
import re
import sys

LABEL_OF_DECIDER = {
    "所有者が決めた": "所有者",
    "所有者が実行を指示したが、個別には答えていない": "所有者（個別には答えていない）",
    "エージェントが issue か `docs/plan.md` の推奨に従った": "エージェント（推奨に従った）",
    "エージェントが推奨なしに選んだ": "エージェント（推奨なし）",
    "エージェントが issue の期待や推奨と違う方を選んだ": "エージェント（issue と違う方）",
}
LABEL_OF_EVIDENCE = {"tested": "実行したテスト", "observed": "観察", "recorded": "記録"}
STRENGTH = ["recorded", "observed", "tested"]

ledger = open(sys.argv[1], encoding="utf-8").read()
overview, sections = ledger.split("\n== 項目ごとの記録\n")
overview = overview.split("\n== 一覧\n")[1].split("\n== ")[0]

in_table = {
    row: (decider, evidence)
    for row, decider, evidence in re.findall(r"^\| `([^`]+)`\n\| .*\n\| (.*)\n\| (.*)$", overview, re.M)
}

differences = []
in_sections = {}
for section in re.split(r"^==== ", sections, flags=re.M)[1:]:
    heading = re.match(r"`([^`]+)`\n", section)
    decider = re.search(r"^誰が決めたか:: (.+?)。", section, re.M)
    if heading is None or decider is None:
        differences.append(f"the section `{section.splitlines()[0]}` has no row name in backticks, or no line of who decided")
        continue
    words = re.findall(r"^\* `(tested|observed|recorded) ", section, re.M)
    strongest = max(words, key=STRENGTH.index) if words else None
    in_sections[heading.group(1)] = (
        LABEL_OF_DECIDER.get(decider.group(1), f"知らない分類「{decider.group(1)}」"),
        LABEL_OF_EVIDENCE.get(strongest, "証拠なし"),
    )

for row in sorted(in_table.keys() | in_sections.keys()):
    if row not in in_table:
        differences.append(f"{row} is not in the overview table")
    elif row not in in_sections:
        differences.append(f"{row} has no section")
    elif in_table[row] != in_sections[row]:
        differences.append(f"{row}: the table says {in_table[row]}, and its section says {in_sections[row]}")

deciders = collections.Counter(decider for decider, _ in in_sections.values())
evidences = collections.Counter(evidence for _, evidence in in_sections.values())
totals = re.search(
    r"^(\d+) 項目のうち、所有者が決めたのは (\d+)、所有者が計画の実行を指示したのは (\d+)、"
    r"エージェントが推奨に従ったのは (\d+)、エージェントが推奨なしに選んだのは (\d+)、"
    r"エージェントが issue の期待や推奨と違う方を選んだのは (\d+) である。"
    r"証拠は、実行したテストが (\d+)、観察が (\d+)、記録が (\d+) である。$",
    overview,
    re.M,
)
counted = [len(in_sections)] + [deciders[label] for label in LABEL_OF_DECIDER.values()] + [evidences[label] for label in LABEL_OF_EVIDENCE.values()]
if totals is None:
    differences.append("the sentence of totals is not there")
elif [int(n) for n in totals.groups()] != counted:
    differences.append(f"the sentence of totals says {totals.groups()}, and the rows count {counted}")

print("; ".join(differences))
sys.exit(1 if differences else 0)
