#!/usr/bin/env python3
"""計画の「試した観察」の表を、コンパイラを実行して確かめる。

表は ../implementation-plan.adoc にある。行ごとに、programs/ のプログラムを1本、2つのコンパイラに渡す。

- 「C の行」の列。`--compiler` のコンパイラで C にして、`main` の本体のうち、数のリテラルを含む行を拾う。
  生成した名前の番号（`_t128`、`mono_14` など）は `N` にする。
- 「探りの記録」の列。`--probe-compiler`（variants-tried-before-the-plan/ の探りのパッチを当てたコンパイラ）で
  型検査だけをして、探りがこのプログラムについて書いた行を拾う。

対応は、表だけが持つ。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261215/issue-246/observations/check-the-table-of-observations-of-the-plan.py \
        --compiler ./zustral --probe-compiler 探りのコンパイラ

1行でも食い違えば、終了コード 1 で終わる。
"""
import argparse
import os
import pathlib
import re
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
PLAN = HERE.parent / "implementation-plan.adoc"
PROGRAMS = HERE / "programs"
ANCHOR_OF_THE_TABLE = "[#table-of-observations"
GENERATED_NAME = re.compile(r"\b(_t|mono_|decl_|meth_)\d+\b")
NUMBER_LITERAL = re.compile(r"\b\d+\b")


def rows_of_the_table() -> list[dict[str, str]]:
    lines = PLAN.read_text().splitlines()
    start = next(index for index, line in enumerate(lines) if line.startswith(ANCHOR_OF_THE_TABLE))
    first, last = [index for index, line in enumerate(lines) if line == "|===" and index > start][:2]
    headers = [header.strip() for header in lines[first + 1].split("|")[1:]]
    # A cell writes C as `+...+`, so that AsciiDoc does not read `((` as an index term.
    cells = [line[1:].strip().replace("`+", "").replace("+`", "").replace("`", "")
             for line in lines[first + 2:last] if line.startswith("|")]
    if len(cells) % len(headers) != 0:
        sys.exit(f"表のセルの数 {len(cells)} が、列の数 {len(headers)} で割り切れない")
    return [dict(zip(headers, cells[index:index + len(headers)])) for index in range(0, len(cells), len(headers))]


def lines_of_main_holding_a_literal(compiler: pathlib.Path, name: str, work: pathlib.Path) -> str:
    output = work / f"{name}.c"
    subprocess.run([str(compiler), "compile", f"{name}.zum", f"--entrypoint={name}:main",
                    "--target-type=c", f"--output={output}"], cwd=PROGRAMS, check=True)
    unit = output.read_text().split(f"BEGIN translation unit for module '{name}'")[1]
    # The function the module's `main` becomes is the one whose comment is "Function" alone.
    body = unit.split("/*\n  Function\n*/\n")[1].split("\n}\n")[0].splitlines()[1:]
    found = [GENERATED_NAME.sub(lambda match: match.group(1) + "N", line.strip()) for line in body]
    found = [line for line in found if NUMBER_LITERAL.search(line)]
    return " / ".join(found) if found else "なし"


def lines_the_probe_wrote(probe_compiler: pathlib.Path, name: str, work: pathlib.Path) -> str:
    log = work / f"{name}.probe.log"
    subprocess.run([str(probe_compiler), "compile", f"{name}.zum", "--target-type=tc"],
                   cwd=PROGRAMS, check=True, env=dict(os.environ, ZUSTRAL_PROBE_TCAST_LOG=str(log)))
    written = []
    for line in log.read_text().splitlines():
        site, where, result = line.split("\t")
        if where.startswith(f"{name}.zum:"):
            written.append(f"{where.split(':')[1]} 行目 {site}: {result}")
    return " / ".join(written) if written else "なし"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", required=True, type=pathlib.Path)
    parser.add_argument("--probe-compiler", required=True, type=pathlib.Path)
    arguments = parser.parse_args()
    rows = rows_of_the_table()
    in_table = {row["プログラム"] for row in rows}
    on_disk = {path.stem for path in PROGRAMS.glob("*.zum")}
    if in_table != on_disk:
        sys.exit(f"表とプログラムが合わない。表だけ: {sorted(in_table - on_disk)}、ファイルだけ: {sorted(on_disk - in_table)}")
    differing = 0
    with tempfile.TemporaryDirectory() as temporary:
        work = pathlib.Path(temporary)
        for row in rows:
            name = row["プログラム"]
            actual = {
                "C の行": lines_of_main_holding_a_literal(arguments.compiler.resolve(), name, work),
                "探りの記録": lines_the_probe_wrote(arguments.probe_compiler.resolve(), name, work),
            }
            for column, value in actual.items():
                if value == row[column]:
                    print(f"ok    {name}  {column}: {value}")
                else:
                    differing += 1
                    print(f"NG    {name}  {column}  期待: {row[column]}  実際: {value}")
    print(f"{len(rows)} 行 {2 * len(rows)} 個のうち、一致 {2 * len(rows) - differing} 個、不一致 {differing} 個")
    return 1 if differing else 0


if __name__ == "__main__":
    sys.exit(main())
