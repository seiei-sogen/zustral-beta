#!/usr/bin/env python3
"""コンパイラが言う「UTF-8 でない最初のバイト」の行と桁を、Python の厳密な UTF-8 の復号と比べる。

境目のバイト（表 3-7 の範囲の端と、その隣）を並べたファイルを作り、1本ずつコンパイルする。
Python の `bytes.decode("utf-8")` が断る位置（`UnicodeDecodeError.start`）から行と桁を数え、
コンパイラのエラーの位置と比べる。Python が受け入れるファイルを、コンパイラが UTF-8 でないと
言わないことも見る。長さ 1 と 2 は全部、長さ 3 から 6 は乱数（種は固定）で選ぶ。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261208/issue-227/observations/compare-the-position-of-the-first-byte-that-is-not-utf-8-with-python.py ./zustral [件数]

1件でも違えば、終了コード 1 で終わる。
"""
import concurrent.futures
import itertools
import json
import os
import pathlib
import random
import subprocess
import sys
import tempfile

BYTES_AT_THE_BOUNDARIES = [0x00, 0x0A, 0x20, 0x41, 0x7F, 0x80, 0x8F, 0x90, 0x9F, 0xA0, 0xBF, 0xC0, 0xC1, 0xC2, 0xDF,
                           0xE0, 0xE1, 0xEC, 0xED, 0xEE, 0xEF, 0xF0, 0xF1, 0xF3, 0xF4, 0xF5, 0xFF]
WHITESPACE_THE_COMPILER_DROPS_AT_THE_END_OF_A_FILE = b" \x0c\n\r\t"
WORDING_OF_THE_ERROR = "The source file is not valid UTF-8"


def position_by_python(content: bytes) -> tuple[int, int] | None:
    content = content.rstrip(WHITESPACE_THE_COMPILER_DROPS_AT_THE_END_OF_A_FILE)
    try:
        content.decode("utf-8")
        return None
    except UnicodeDecodeError as error:
        before = content[:error.start]
        return (1 + before.count(b"\n"), error.start - (before.rfind(b"\n") + 1))


def position_by_compiler(compiler: str, content: bytes) -> tuple[int, int] | str | None:
    with tempfile.TemporaryDirectory() as work:
        pathlib.Path(work, "T.zum").write_bytes(content)
        ran = subprocess.run([compiler, "compile", "T.zum", "--target-type=tc", "--error-format=json"], cwd=work, capture_output=True)
    if ran.returncode == 0:
        return None
    try:
        error = json.loads(ran.stderr.decode("utf-8"))
    except UnicodeDecodeError:
        return "出力が UTF-8 でない"
    if not error["text"][0]["content"].startswith(WORDING_OF_THE_ERROR):
        return None
    return (error["span"]["startp"]["line"], error["span"]["startp"]["column"])


def main() -> int:
    compiler = os.path.abspath(sys.argv[1])
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 6000
    random.seed(227)
    contents = [bytes(sequence) for length in (1, 2) for sequence in itertools.product(BYTES_AT_THE_BOUNDARIES, repeat=length)]
    while len(contents) < count:
        contents.append(bytes(random.choice(BYTES_AT_THE_BOUNDARIES) for _ in range(random.randint(3, 6))))
    with concurrent.futures.ThreadPoolExecutor(max_workers=16) as pool:
        by_compiler = list(pool.map(lambda content: position_by_compiler(compiler, content), contents))
    differing = [(content, position_by_python(content), position) for content, position in zip(contents, by_compiler)
                 if position_by_python(content) != position]
    for content, by_python, position in differing[:20]:
        print(f"違う  {content.hex(' ')}  Python: {by_python}  コンパイラ: {position}")
    not_utf8 = sum(1 for content in contents if position_by_python(content) is not None)
    print(f"{len(contents)} 件（うち UTF-8 でないもの {not_utf8} 件）、違い {len(differing)} 件")
    return 1 if differing else 0


if __name__ == "__main__":
    sys.exit(main())
