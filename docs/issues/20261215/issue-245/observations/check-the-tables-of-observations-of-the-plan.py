#!/usr/bin/env python3
"""計画の「試した観察」の表を、コンパイラを実行して確かめる。

表は ../implementation-plan.adoc の、`[#table-of-` で始まる見出しを付けた表である。
`--column` に表の列の見出しを渡す。その列を持つ表の、行ごとに、programs/ のプログラムを
1本コンパイルして実行し、結果を、その列のセルと比べる。対応は、表だけが持つ。

使い方（リポジトリのルートで、nix-shell の中で）:
    python3 docs/issues/20261215/issue-245/observations/check-the-tables-of-observations-of-the-plan.py \
        --compiler ./zustral --column 直した後

列「いまのコンパイラ」には、直す前のコミット（d19e4bc1）でビルドしたコンパイラを渡す。
`--other-rows-as 直した後` を足すと、`--column` の列を持つ表にないプログラムも実行して、
列「直した後」と比べる。ほかの置き方の表は、計画の直し方と違う行だけを並べているからである。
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
ANCHOR_OF_A_TABLE = "[#table-of-"


def tables_of_the_plan() -> list[list[dict[str, str]]]:
    lines = PLAN.read_text().splitlines()
    tables = []
    for start in (index for index, line in enumerate(lines) if line.startswith(ANCHOR_OF_A_TABLE)):
        first, last = [index for index, line in enumerate(lines) if line == "|===" and index > start][:2]
        headers = [header.strip() for header in lines[first + 1].split("|")[1:]]
        # A result is written `+...+`, so that AsciiDoc shows it as it is (doesn't keeps its quote).
        cells = [line[1:].strip().removeprefix("`+").removesuffix("+`").replace("`", "")
                 for line in lines[first + 2:last] if line.startswith("|")]
        if len(cells) % len(headers) != 0:
            sys.exit(f"{lines[start]} の表のセルの数 {len(cells)} が、列の数 {len(headers)} で割り切れない")
        tables.append([dict(zip(headers, cells[index:index + len(headers)]))
                       for index in range(0, len(cells), len(headers))])
    return tables


def first_sentence(text: str) -> str:
    line = text.replace("`", "").splitlines()[0].strip()
    end = line.find(". ")
    return line if end < 0 else line[:end + 1]


def result_of(compiler: pathlib.Path, name: str, work: pathlib.Path) -> str:
    binary = work / f"{name}.bin"
    compiled = subprocess.run(
        [str(compiler), "compile", f"{name}.zum", f"--entrypoint={name}:main", f"--output={binary}", "--error-format=json"],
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
    return f"{error['kind']}（{place}）: {first_sentence(description)}"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", required=True, type=pathlib.Path)
    parser.add_argument("--column", required=True)
    parser.add_argument("--other-rows-as", help="この列を持たない表の行を、この列と比べる")
    arguments = parser.parse_args()
    tables = tables_of_the_plan()
    every_program_in_a_table = {row["プログラム"] for table in tables for row in table}
    on_disk = {path.stem for path in PROGRAMS.glob("*.zum")}
    if every_program_in_a_table != on_disk:
        sys.exit(f"表とプログラムが合わない。表だけ: {sorted(every_program_in_a_table - on_disk)}、"
                 f"ファイルだけ: {sorted(on_disk - every_program_in_a_table)}")
    rows = [row for table in tables for row in table if arguments.column in row]
    if not rows:
        sys.exit(f"列 {arguments.column} を持つ表がない")
    if arguments.other_rows_as:
        # The table of a variant lists only the programs where it differs from the column given here.
        listed = {row["プログラム"] for row in rows}
        rows += [{"プログラム": row["プログラム"], arguments.column: row[arguments.other_rows_as]}
                 for table in tables for row in table
                 if row["プログラム"] not in listed and arguments.other_rows_as in row]
    differing = 0
    with tempfile.TemporaryDirectory() as temporary:
        for row in rows:
            actual = result_of(arguments.compiler.resolve(), row["プログラム"], pathlib.Path(temporary))
            if actual == row[arguments.column]:
                print(f"ok    {row['プログラム']}  {actual}")
            else:
                differing += 1
                print(f"NG    {row['プログラム']}  期待: {row[arguments.column]}  実際: {actual}")
    print(f"{len(rows)} 件のうち、一致 {len(rows) - differing} 件、不一致 {differing} 件（列: {arguments.column}）")
    return 1 if differing else 0


if __name__ == "__main__":
    sys.exit(main())
