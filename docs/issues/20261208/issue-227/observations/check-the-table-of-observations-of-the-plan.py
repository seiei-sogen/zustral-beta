#!/usr/bin/env python3
"""計画の「試した観察」の表を、コンパイラを実行して確かめる。

表は ../implementation-plan.adoc にある。行ごとに、下の OBSERVATIONS のファイルを一時ディレクトリに置き、
引数を渡してコンパイラを実行して、結果を、表の列（「直す前」か「直した後」）と比べる。
何を置くかは、このスクリプトが持つ。UTF-8 でない名前のファイルは、リポジトリに置けないからである。
結果は、表だけが持つ。表とスクリプトで記号が合わなければ、実行しない。

結果は、次のどれかである。
    終了 0
    UTF-8 でない                       エラーの出力が、UTF-8 として読めない
    種類（位置）: 説明の最初の文        位置は「ファイル の 行 桁」か「位置なし」
`--error-format=json` を付けた実行と、付けない実行の、両方を見る。2つの結果が違えば、不一致にする。

使い方（リポジトリのルートで、nix-shell の中で）:
    python3 docs/issues/20261208/issue-227/observations/check-the-table-of-observations-of-the-plan.py \
        --compiler ./zustral --column after-the-fix

`--column before-the-fix` には、直す前のコミットでビルドしたコンパイラを渡す。
1行でも食い違えば、終了コード 1 で終わる。
"""
import argparse
import dataclasses
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
PLAN = HERE.parent / "implementation-plan.adoc"
ANCHOR_OF_THE_TABLE = "[#table-of-observations"
HEADER_OF_COLUMN = {"before-the-fix": "直す前", "after-the-fix": "直した後"}
NOT_UTF8 = b"\xff\xfe"
JSON_FORMAT = b"--error-format=json"
TYPE_CHECK_ONLY = b"--target-type=tc"
PLAIN_ERROR = re.compile(
    r"Error:\n  Title: (?P<kind>.*)\n  Module:\n.*\n  Location:\n"
    r"(?:    Filename: '(?P<filename>.*)'\n    From: line (?P<line>\d+), column (?P<column>\d+)\n.*\n|    \[no span available\]\n)"
    r"  Description:\n    (?P<description>.*)\n")


@dataclasses.dataclass
class Observation:
    files: dict[bytes, bytes]
    arguments: list[bytes]
    environment: dict[bytes, bytes] = dataclasses.field(default_factory=dict)
    also_as_json: bool = True


def program(*lines_of_main: bytes, pragma: bytes = b"") -> bytes:
    return (pragma + b"module body T is\n    function main(): ExitCode is\n"
            + b"".join(b"        " + line + b"\n" for line in lines_of_main)
            + b"        return ExitSuccess();\n    end;\nend module body.\n")


WITHOUT_ERROR = program(b"skip;")
WITH_TYPE_ERROR = program(b"let x: Int32 := true;")
INTERFACE_WITH_NOT_UTF8_IN_A_COMMENT = b"module T is\n    -- " + NOT_UTF8 + b"\n    function main(): ExitCode;\nend module.\n"
JAPANESE = "売上 ✓ 🍣".encode()
NAMED_NOT_UTF8 = b"T" + NOT_UTF8 + b".zum"
BUILD = [b"compile", b"T.zum", b"--entrypoint=T:main"]
EMBED = b'let x: Int32 := @embed(Int32, "undeclared_%s");'
# ASCII only. The C compiler writes the message of the attribute with the escapes of C read: the bytes 0xFF and 0xFE.
EMBED_OF_C_ESCAPES_THAT_THE_C_COMPILER_WRITES_AS_BYTES = (
    rb'let x: Int32 := @embed(Int32, "({ extern int f(void) __attribute__((error(\"\xff\xfe\"))); f(); })");')

OBSERVATIONS: dict[str, Observation] = {
    "S01": Observation({b"T.zum": program(b"skip; -- " + NOT_UTF8)}, [b"compile", b"T.zum", TYPE_CHECK_ONLY]),
    "S02": Observation({b"T.zum": program(b"let x: Int32 := true; -- " + NOT_UTF8)}, [b"compile", b"T.zum", TYPE_CHECK_ONLY]),
    "S03": Observation({b"T.zum": program(b"-- " + NOT_UTF8, b"let x: Int32 := true;")}, [b"compile", b"T.zum", TYPE_CHECK_ONLY]),
    "S04": Observation({b"T.zum": program(NOT_UTF8)}, [b"compile", b"T.zum", TYPE_CHECK_ONLY]),
    "S05": Observation({b"T.zum": program(b'printLn("a\\' + NOT_UTF8 + b'b");')}, [b"compile", b"T.zum", TYPE_CHECK_ONLY]),
    "S06": Observation({b"T.zui": INTERFACE_WITH_NOT_UTF8_IN_A_COMMENT, b"T.zum": WITH_TYPE_ERROR}, [b"compile", b"T.zui,T.zum", TYPE_CHECK_ONLY]),
    "S07": Observation({b"T.zum": program(b'printLn("' + "売上".encode("shift_jis") + b'");')}, [b"compile", b"T.zum", TYPE_CHECK_ONLY]),
    "S08": Observation({b"T.zum": program(b"-- " + JAPANESE, b'printLn("' + JAPANESE + b'");')}, BUILD + [b"--output=t"]),
    "S09": Observation({b"T.zum": program(b"skip;", b"\xff").replace(b"\n", b"\r\n")}, [b"compile", b"T.zum", TYPE_CHECK_ONLY]),
    "S10": Observation({b"T.zum": program(b"skip;", b"$").replace(b"\n", b"\r\n")}, [b"compile", b"T.zum", TYPE_CHECK_ONLY]),
    "L01": Observation({b"T.zum": program("é".encode())}, [b"compile", b"T.zum", TYPE_CHECK_ONLY]),
    "L02": Observation({b"T.zum": "﻿".encode() + WITHOUT_ERROR}, [b"compile", b"T.zum", TYPE_CHECK_ONLY]),
    "L03": Observation({b"T.zum": program("🍣".encode())}, [b"compile", b"T.zum", TYPE_CHECK_ONLY]),
    "A01": Observation({NAMED_NOT_UTF8: WITH_TYPE_ERROR}, [b"compile", NAMED_NOT_UTF8, TYPE_CHECK_ONLY]),
    "A02": Observation({}, [b"compile", NAMED_NOT_UTF8, TYPE_CHECK_ONLY]),
    "A03": Observation({NAMED_NOT_UTF8: WITHOUT_ERROR}, [b"compile", NAMED_NOT_UTF8, TYPE_CHECK_ONLY]),
    "A04": Observation({b"T.zum": WITHOUT_ERROR}, BUILD + [b"--target-type=c", b"--output=no" + NOT_UTF8 + b"/o.c"]),
    "A05": Observation({b"T.zum": WITHOUT_ERROR}, BUILD + [b"--output=t" + NOT_UTF8]),
    "A06": Observation({}, [b"cmd" + NOT_UTF8]),
    "A07": Observation({b"T.zum": WITHOUT_ERROR}, [b"compile", b"T.zum", b"--target-type=c", b"--output=o.c", b"--entrypoint=M" + NOT_UTF8 + b":main"]),
    "A08": Observation({b"T.zum": WITHOUT_ERROR}, [b"compile", b"T.zum", b"--target-type=c", b"--output=o.c", b"--entrypoint=T:f" + NOT_UTF8]),
    "A09": Observation({b"T.zum": WITHOUT_ERROR}, [b"compile", b"T.zum", b"--target-type=x" + NOT_UTF8]),
    "A10": Observation({}, [b"compile", b"a" + NOT_UTF8 + b",b,c", TYPE_CHECK_ONLY]),
    "A11": Observation({b"T.zum": WITHOUT_ERROR}, [b"compile", b"T.zum", TYPE_CHECK_ONLY, b"--error-format=x" + NOT_UTF8], also_as_json=False),
    "A12": Observation({b"T.zum": WITHOUT_ERROR}, [b"compile", b"T.zum", TYPE_CHECK_ONLY, b"--opt" + NOT_UTF8 + b"=1"]),
    "A13": Observation({}, [b"compile", b"--a=b=c", NAMED_NOT_UTF8, TYPE_CHECK_ONLY]),
    "E01": Observation({b"T.zum": WITHOUT_ERROR}, BUILD + [b"--output=t"], environment={b"TMPDIR": b"/nonexistent" + NOT_UTF8}),
    "E02": Observation({b"T.zum": program(EMBED % NOT_UTF8, pragma=b"pragma Unsafe_Module;\n")}, BUILD + [b"--output=t"]),
    "E03": Observation({b"T.zum": program(EMBED % JAPANESE, pragma=b"pragma Unsafe_Module;\n")}, BUILD + [b"--output=t"]),
    "E04": Observation({b"T.zum": program(EMBED_OF_C_ESCAPES_THAT_THE_C_COMPILER_WRITES_AS_BYTES, pragma=b"pragma Unsafe_Module;\n")}, BUILD + [b"--output=t"]),
}


def rows_of_the_table() -> list[dict[str, str]]:
    lines = PLAN.read_text().splitlines()
    start = next(index for index, line in enumerate(lines) if line.startswith(ANCHOR_OF_THE_TABLE))
    first, last = [index for index, line in enumerate(lines) if line == "|===" and index > start][:2]
    cells = [line[1:].strip().replace("`", "") for line in lines[first + 1:last] if line.startswith("|")]
    headers = [header.strip() for header in lines[first + 1].split("|")[1:]]
    cells = cells[1:]  # The header line is one line that holds every header.
    if len(cells) % len(headers) != 0:
        sys.exit(f"表のセルの数 {len(cells)} が、列の数 {len(headers)} で割り切れない")
    return [dict(zip(headers, cells[index:index + len(headers)])) for index in range(0, len(cells), len(headers))]


def result_text(kind: str, filename: str | None, line: object, column: object, description: str) -> str:
    place = f"{filename} の {line} 行 {column} 桁" if filename is not None else "位置なし"
    end = description.find(". ")
    sentence = description if end < 0 else description[:end + 1]
    readable = "".join(character if character.isprintable() else f"<U+{ord(character):04X}>" for character in sentence)
    return f"{kind}（{place}）: {readable}"


def result_of_json(error_output: str) -> str:
    error = json.loads(error_output)
    description = ""
    for piece in error["text"]:
        if piece["type"] == "break":
            break
        description += piece["content"]
    span = error["span"]
    if span is None:
        return result_text(error["kind"], None, None, None, description)
    return result_text(error["kind"], span["filename"], span["startp"]["line"], span["startp"]["column"], description)


def result_of_plain(error_output: str) -> str:
    error = PLAIN_ERROR.match(error_output)
    if error is None:
        return "平文のエラーの形でない: " + error_output[:80]
    return result_text(error["kind"], error["filename"], error["line"], error["column"], error["description"].replace("`", ""))


def result_of_run(compiler: pathlib.Path, observation: Observation, as_json: bool) -> str:
    with tempfile.TemporaryDirectory() as work:
        for name, content in observation.files.items():
            with open(os.path.join(os.fsencode(work), name), "wb") as file:
                file.write(content)
        arguments = observation.arguments + ([JSON_FORMAT] if as_json else [])
        ran = subprocess.run([os.fsencode(compiler)] + arguments, cwd=work, capture_output=True,
                             env={**os.environb, **observation.environment})
    if ran.returncode == 0:
        return "終了 0"
    try:
        error_output = ran.stderr.decode("utf-8")
    except UnicodeDecodeError:
        return "UTF-8 でない"
    return result_of_json(error_output) if as_json else result_of_plain(error_output)


def result_of(compiler: pathlib.Path, observation: Observation) -> str:
    plain = result_of_run(compiler, observation, as_json=False)
    if not observation.also_as_json:
        return plain
    as_json = result_of_run(compiler, observation, as_json=True)
    return plain if plain == as_json else f"形式で違う。JSON: {as_json}、平文: {plain}"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", required=True, type=pathlib.Path)
    parser.add_argument("--column", required=True, choices=sorted(HEADER_OF_COLUMN))
    arguments = parser.parse_args()
    column = HEADER_OF_COLUMN[arguments.column]
    rows = rows_of_the_table()
    in_table = [row["記号"] for row in rows]
    if sorted(in_table) != sorted(OBSERVATIONS):
        sys.exit(f"表とスクリプトが合わない。表だけ: {sorted(set(in_table) - set(OBSERVATIONS))}、"
                 f"スクリプトだけ: {sorted(set(OBSERVATIONS) - set(in_table))}")
    differing = 0
    for row in rows:
        actual = result_of(arguments.compiler.resolve(), OBSERVATIONS[row["記号"]])
        if actual == row[column]:
            print(f"ok    {row['記号']}  {actual}")
        else:
            differing += 1
            print(f"NG    {row['記号']}  期待: {row[column]}  実際: {actual}")
    version_of_cc = subprocess.run(["cc", "--version"], capture_output=True, text=True).stdout.splitlines()[0]
    print(f"{len(rows)} 件のうち、一致 {len(rows) - differing} 件、不一致 {differing} 件（列: {column}、cc: {version_of_cc}）")
    return 1 if differing else 0


if __name__ == "__main__":
    sys.exit(main())
