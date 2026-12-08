#!/usr/bin/env python3
"""計画が記録から引いた行と、時間の表の行が、記録にあることを確かめる。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261208/issue-228/measurements/check-that-lines-quoted-in-the-plan-are-in-the-records.py PLAN.adoc

計画は、記録を、題の付いたブロックで引く。題は、計画のディレクトリから見た、記録のファイルのパスである。

    .`measurements/before-the-fix/instruction-counts-of-each-shape.txt` から
    ----
    union-per-type	1600: 6,266,835,361	3200: 17,004,204,820	比 2.71
    ----

`----` のブロックでは、どの行も、そのファイルの行でなければならない。`…` だけの行は、省いた印なので、比べない。
`|===` の表では、「| `」で始まる行が、`rows-of-the-table-of-compile-times.py` がそのファイルから書き出す行でなければならない。
比べる前に、行の前後の空白を取り、続いた空白を1つにする。
記録にない行があれば、その行を出して、終了コード 1 で終わる。引いた行が1つもないときも、終了コード 1 で終わる。
"""
import pathlib
import re
import subprocess
import sys

TITLE_OF_QUOTING_BLOCK = re.compile(r"^\.`([^`]+)` から$")
SCRIPT_THAT_WRITES_ROWS_OF_TIMES = pathlib.Path(__file__).with_name("rows-of-the-table-of-compile-times.py")


def with_single_spaces(line: str) -> str:
    return " ".join(line.split())


def lines_that_may_be_quoted_from(record: pathlib.Path) -> set[str]:
    """記録の行。時間の記録（`.tsv`）なら、そこから書き出す表の行も入る。"""
    lines = record.read_text().splitlines()
    if record.suffix == ".tsv":
        lines += subprocess.run([sys.executable, str(SCRIPT_THAT_WRITES_ROWS_OF_TIMES), str(record)],
                                check=True, capture_output=True, text=True).stdout.splitlines()
    return {with_single_spaces(line) for line in lines}


def quoted_lines_missing_from_the_records(plan: pathlib.Path) -> tuple[int, list[str]]:
    """引いた行の数と、記録にない行（`ファイル: 行` の形）を返す。"""
    quoted, missing = 0, []
    record_name, lines_of_record, delimiter_of_open_block = None, set(), None
    for line in plan.read_text().splitlines():
        if delimiter_of_open_block is None:
            if title := TITLE_OF_QUOTING_BLOCK.match(line):
                record_name = title.group(1)
                lines_of_record = lines_that_may_be_quoted_from(plan.parent / record_name)
            elif record_name and line in ("----", "|==="):
                delimiter_of_open_block = line
            elif not line.startswith("["):
                record_name = None
        elif line == delimiter_of_open_block:
            record_name, delimiter_of_open_block = None, None
        elif with_single_spaces(line) != "…" and (delimiter_of_open_block == "----" or line.startswith("| `")):
            quoted += 1
            if with_single_spaces(line) not in lines_of_record:
                missing.append(f"{record_name}: {line}")
    return quoted, missing


if __name__ == "__main__":
    quoted, missing = quoted_lines_missing_from_the_records(pathlib.Path(sys.argv[1]))
    print("\n".join(missing + [f"引いた行 {quoted} 件、記録にない行 {len(missing)} 件"]))
    sys.exit(1 if missing or not quoted else 0)
