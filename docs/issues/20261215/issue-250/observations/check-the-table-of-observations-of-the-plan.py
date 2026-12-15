#!/usr/bin/env python3
"""計画の「試した観察」の表を、コンパイラを実行して確かめる。

表は ../implementation-plan.adoc にある。行ごとに、programs/ のプログラムを1本コンパイルして
実行し、結果を、表の列（「いまのコンパイラ」か「直した後」）と比べる。対応は、表だけが持つ。
docs/issues/20261208/issue-191/observations/ の同じ名前のスクリプトと、同じ作りである。

使い方（リポジトリのルートで、nix-shell の中で）:
    python3 docs/issues/20261215/issue-250/observations/check-the-table-of-observations-of-the-plan.py \
        --compiler ./zustral --column after-the-fix [--c-compiler clang]

`--column before-the-fix` には、直す前のコミットでビルドしたコンパイラを渡す。
`--c-compiler` を渡すと、その C コンパイラを `cc` の名前で `PATH` の先頭に置く。
1行でも食い違えば、終了コード 1 で終わる。
"""
import argparse
import json
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
PLAN = HERE.parent / "implementation-plan.adoc"
PROGRAMS = HERE / "programs"
ANCHOR_OF_THE_TABLE = "[#table-of-observations"
HEADER_OF_COLUMN = {"before-the-fix": "いまのコンパイラ", "after-the-fix": "直した後"}


def rows_of_the_table() -> list[dict[str, str]]:
    lines = PLAN.read_text().splitlines()
    start = next(index for index, line in enumerate(lines) if line.startswith(ANCHOR_OF_THE_TABLE))
    first, last = [index for index, line in enumerate(lines) if line == "|===" and index > start][:2]
    headers = [header.strip() for header in lines[first + 1].split("|")[1:]]
    # The header line is one line that holds every header; each cell after it is a line.
    cells = [line[1:].strip().replace("`", "") for line in lines[first + 2:last] if line.startswith("|")]
    if len(cells) % len(headers) != 0:
        sys.exit(f"表のセルの数 {len(cells)} が、列の数 {len(headers)} で割り切れない")
    return [dict(zip(headers, cells[index:index + len(headers)])) for index in range(0, len(cells), len(headers))]


def first_sentence(text: str) -> str:
    line = text.replace("`", "").splitlines()[0].strip()
    end = line.find(". ")
    return line if end < 0 else line[:end + 1]


def result_of(compiler: pathlib.Path, name: str, work: pathlib.Path, environment: dict[str, str]) -> str:
    binary = work / f"{name}.bin"
    compiled = subprocess.run(
        [str(compiler), "compile", f"{name}.zum", f"--entrypoint={name}:main", f"--output={binary}", "--error-format=json"],
        cwd=PROGRAMS, env=environment, capture_output=True, text=True)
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
    result = f"{error['kind']}（{place}）: {first_sentence(description)}"
    # The C compiler's own first error says which C name collides. Its wording is gcc's.
    c_errors = [line.split("error: ", 1)[1] for piece in error["text"] for line in piece.get("content", "").splitlines()
                if "error: " in line]
    return result + (f" C の最初のエラー: {c_errors[0]}" if c_errors else "")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", required=True, type=pathlib.Path)
    parser.add_argument("--column", required=True, choices=sorted(HEADER_OF_COLUMN))
    parser.add_argument("--c-compiler")
    arguments = parser.parse_args()
    column = HEADER_OF_COLUMN[arguments.column]
    rows = rows_of_the_table()
    in_table = {row["プログラム"] for row in rows}
    on_disk = {path.stem for path in PROGRAMS.glob("*.zum")}
    if in_table != on_disk:
        sys.exit(f"表とプログラムが合わない。表だけ: {sorted(in_table - on_disk)}、ファイルだけ: {sorted(on_disk - in_table)}")
    with tempfile.TemporaryDirectory() as temporary:
        work = pathlib.Path(temporary)
        environment = dict(os.environ)
        if arguments.c_compiler:
            real = shutil.which(arguments.c_compiler) or sys.exit(f"{arguments.c_compiler} が PATH にない")
            wrapper = work / "bin" / "cc"
            wrapper.parent.mkdir()
            wrapper.write_text(f'#!/bin/sh\nexec {real} "$@"\n')
            wrapper.chmod(0o755)
            environment["PATH"] = f"{wrapper.parent}:{environment['PATH']}"
        version_of_cc = subprocess.run(["cc", "--version"], env=environment, capture_output=True, text=True).stdout.splitlines()[0]
        differing = 0
        for row in rows:
            actual = result_of(arguments.compiler.resolve(), row["プログラム"], work, environment)
            if actual == row[column]:
                print(f"ok    {row['プログラム']}  {actual}")
            else:
                differing += 1
                print(f"NG    {row['プログラム']}  期待: {row[column]}  実際: {actual}")
    print(f"{len(rows)} 件のうち、一致 {len(rows) - differing} 件、不一致 {differing} 件"
          f"（列: {column}、cc: {version_of_cc}）")
    return 1 if differing else 0


if __name__ == "__main__":
    sys.exit(main())
