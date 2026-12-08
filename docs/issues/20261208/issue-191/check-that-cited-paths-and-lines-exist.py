#!/usr/bin/env python3
"""事前調査の JSON が引いている `パス:行` が、調査した時点の木に実在するかを確かめる。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261208/issue-191/check-that-cited-paths-and-lines-exist.py [JSON のパス]

JSON のすべての文字列から `パス:行` と `パス:行-行` を拾い、ファイルがあることと、
その行があることを確かめる。1つでも欠けていれば、欠けたものを出して、終了コード 1 で終わる。
拾うパスは、`/` を含むか、拡張子を持つものである。`Makefile:3` のような、どちらもないものは拾わない。

行番号は、調査した時点の木のものである。その木のコミットは、JSON の `meta.git_ref` が書いている。
作業ツリーではなく、そのコミットのファイルを `git show` で読む。後の修正で行がずれても、
結果は変わらない。`meta.git_ref` が挙げるコミットのうち、このクローンにある最初のものを使う。
"""
import json
import pathlib
import re
import subprocess
import sys

REPORT_BESIDE_THIS_SCRIPT = pathlib.Path(__file__).with_name("pre-investigation-report.json")
CITATION = re.compile(r"(?<![\w./-])((?:[\w.-]+/)+[\w.-]+|[\w.-]+\.[A-Za-z]+):(\d+)(?:-(\d+))?")
COMMIT = re.compile(r"[0-9a-f]{40}")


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
    report = json.loads((pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else REPORT_BESIDE_THIS_SCRIPT).read_text())
    commit = next((commit for commit in COMMIT.findall(report["meta"]["git_ref"])
                   if subprocess.run(["git", "cat-file", "-e", commit + "^{commit}"], capture_output=True).returncode == 0), None)
    if commit is None:
        sys.exit(f"meta.git_ref のコミットが、このクローンにない: {report['meta']['git_ref']}")
    citations = sorted({match.groups() for text in every_string_of(report) for match in CITATION.finditer(text)},
                       key=lambda citation: (citation[0], int(citation[1]), int(citation[2] or 0)))
    line_counts = {}
    missing = []
    for path, first, last in citations:
        if path not in line_counts:
            shown = subprocess.run(["git", "show", f"{commit}:{path}"], capture_output=True)
            line_counts[path] = len(shown.stdout.decode(errors="replace").splitlines()) if shown.returncode == 0 else None
        cited = f"{path}:{first}" + (f"-{last}" if last else "")
        if line_counts[path] is None:
            missing.append(f"ファイルがない: {cited}")
        elif int(last or first) > line_counts[path] or int(first) < 1:
            missing.append(f"行がない（{line_counts[path]} 行のファイル）: {cited}")
    for line in missing:
        print(line)
    print(f"引用 {len(citations)} 件、欠け {len(missing)} 件（コミット {commit[:8]} の木）")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
