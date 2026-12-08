#!/usr/bin/env python3
"""事前調査の JSON が引いている `パス:行` が、リポジトリに実在するかを確かめる。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261208/issue-191/check-that-cited-paths-and-lines-exist.py [JSON のパス]

JSON のすべての文字列から `パス:行` と `パス:行-行` を拾い、ファイルがあることと、
その行があることを確かめる。1つでも欠けていれば、欠けたものを出して、終了コード 1 で終わる。
"""
import json
import pathlib
import re
import sys

REPORT_BESIDE_THIS_SCRIPT = pathlib.Path(__file__).with_name("pre-investigation-report.json")
CITATION = re.compile(r"(?<![\w./-])((?:[\w.-]+/)*[\w.-]+\.[A-Za-z]+):(\d+)(?:-(\d+))?")


def every_string_of(value):
    if isinstance(value, str):
        yield value
    elif isinstance(value, dict):
        for inner in value.values():
            yield from every_string_of(inner)
    elif isinstance(value, list):
        for inner in value:
            yield from every_string_of(inner)


def main() -> int:
    report = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else REPORT_BESIDE_THIS_SCRIPT
    citations = sorted({match.groups() for text in every_string_of(json.loads(report.read_text()))
                        for match in CITATION.finditer(text)})
    line_counts = {}
    missing = []
    for path, first, last in citations:
        if path not in line_counts:
            file = pathlib.Path(path)
            line_counts[path] = len(file.read_text(errors="replace").splitlines()) if file.is_file() else None
        cited = f"{path}:{first}" + (f"-{last}" if last else "")
        if line_counts[path] is None:
            missing.append(f"ファイルがない: {cited}")
        elif int(last or first) > line_counts[path] or int(first) < 1:
            missing.append(f"行がない（{line_counts[path]} 行のファイル）: {cited}")
    for line in missing:
        print(line)
    print(f"引用 {len(citations)} 件、欠け {len(missing)} 件")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
