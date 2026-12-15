#!/usr/bin/env python3
"""計画の「計画を書く前に試した観察」の表を、プログラムをコンパイルして実行して確かめる（issue #232）。

表は ../implementation-plan.adoc にある。行ごとに、programs/ のプログラムを1本、標準ライブラリの
Standard.Equality と Standard.Order と一緒にコンパイルして実行し、結果を、表の列
（「直す前」か「直した後（試作）」）と比べる。対応は、表だけが持つ。

使い方（リポジトリのルートで、nix-shell の中で）:
    python3 docs/issues/20261215/issue-232/observations/check-the-table-of-observations-of-the-plan.py \
        --compiler ./zustral --standard standard/src --column before-the-fix

`--standard` は、Equality.zui などを置いたディレクトリである。「直した後（試作）」の列には、
試作のパッチを当てた木の standard/src を渡す（record-the-observations-before-and-after-the-rename.sh）。
1行でも食い違えば、終了コード 1 で終わる。
"""
import argparse
import json
import pathlib
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
PLAN = HERE.parent / "implementation-plan.adoc"
PROGRAMS = HERE / "programs"
ANCHOR_OF_THE_TABLE = "[#table-of-observations"
HEADER_OF_COLUMN = {"before-the-fix": "直す前", "after-the-fix": "直した後（試作）"}


def rows_of_the_table() -> list[dict[str, str]]:
    lines = PLAN.read_text().splitlines()
    start = next(index for index, line in enumerate(lines) if line.startswith(ANCHOR_OF_THE_TABLE))
    first, last = [index for index, line in enumerate(lines) if line == "|===" and index > start][:2]
    headers = [header.strip() for header in lines[first + 1].split("|")[1:]]
    cells = [line[1:].strip().replace("`", "") for line in lines[first + 2:last] if line.startswith("|")]
    if len(cells) % len(headers) != 0:
        sys.exit(f"表のセルの数 {len(cells)} が、列の数 {len(headers)} で割り切れない")
    return [dict(zip(headers, cells[index:index + len(headers)])) for index in range(0, len(cells), len(headers))]


def result_of(compiler: pathlib.Path, standard: pathlib.Path, name: str, work: pathlib.Path) -> str:
    binary = work / f"{name}.bin"
    modules = [f"{standard}/{module}.zui,{standard}/{module}.zum" for module in ("Equality", "Order")]
    compiled = subprocess.run(
        [str(compiler), "compile", *modules, f"{name}.zum", f"--entrypoint={name}:main", f"--output={binary}",
         "--error-format=json"],
        cwd=PROGRAMS, capture_output=True, text=True)
    if compiled.returncode == 0:
        ran = subprocess.run([str(binary)], capture_output=True, text=True)
        exit_code = "" if ran.returncode == 0 else f"（終了コード {ran.returncode}）"
        return "出力 " + " ".join(ran.stdout.split()) + exit_code
    error = json.loads(compiled.stderr or compiled.stdout)
    description = ""
    for piece in error["text"]:
        if piece["type"] == "break":
            break
        description += piece["content"]
    span = error.get("span")
    place = f"{span['startp']['line']} 行目" if span else "位置なし"
    return f"{error['kind']}（{place}）: {description.strip()}"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", required=True, type=pathlib.Path)
    parser.add_argument("--standard", required=True, type=pathlib.Path)
    parser.add_argument("--column", required=True, choices=sorted(HEADER_OF_COLUMN))
    arguments = parser.parse_args()
    column = HEADER_OF_COLUMN[arguments.column]
    rows = rows_of_the_table()
    in_table = {row["プログラム"] for row in rows}
    on_disk = {path.stem for path in PROGRAMS.glob("*.zum")}
    if in_table != on_disk:
        sys.exit(f"表とプログラムが合わない。表だけ: {sorted(in_table - on_disk)}、ファイルだけ: {sorted(on_disk - in_table)}")
    differing = 0
    with tempfile.TemporaryDirectory() as temporary:
        for row in rows:
            actual = result_of(arguments.compiler.resolve(), arguments.standard.resolve(), row["プログラム"], pathlib.Path(temporary))
            if actual == row[column]:
                print(f"ok    {row['プログラム']}  {actual}")
            else:
                differing += 1
                print(f"NG    {row['プログラム']}  期待: {row[column]}  実際: {actual}")
    print(f"{len(rows)} 件のうち、一致 {len(rows) - differing} 件、不一致 {differing} 件（列: {column}）")
    return 1 if differing else 0


if __name__ == "__main__":
    sys.exit(main())
