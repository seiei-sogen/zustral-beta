#!/usr/bin/env python3
"""programs/ のプログラムを1本、渡したコンパイラでコンパイルして実行し、結果を1行で言う。

通れば「出力 」に、プログラムが出力した値を空白でつないだものを続ける。
断られれば、エラーの種類、行、説明の最初の文を言う。

使い方（nix-shell の中で）:
    python3 compile-and-run-a-program-and-say-what-happened.py コンパイラ プログラムの名前
"""
import json
import pathlib
import subprocess
import sys
import tempfile

PROGRAMS = pathlib.Path(__file__).resolve().parent / "programs"


def first_sentence(text: str) -> str:
    line = text.replace("`", "").splitlines()[0].strip()
    end = line.find(". ")
    return line if end < 0 else line[:end + 1]


def main() -> int:
    compiler = pathlib.Path(sys.argv[1]).resolve()
    name = sys.argv[2]
    with tempfile.TemporaryDirectory() as work:
        binary = pathlib.Path(work) / f"{name}.bin"
        compiled = subprocess.run(
            [str(compiler), "compile", f"{name}.zum", f"--entrypoint={name}:main", f"--output={binary}", "--error-format=json"],
            cwd=PROGRAMS, capture_output=True, text=True)
        if compiled.returncode == 0:
            ran = subprocess.run([str(binary)], capture_output=True, text=True)
            exit_code = "" if ran.returncode == 0 else f"（終了コード {ran.returncode}）"
            print(f"{name}: 出力 " + " ".join(ran.stdout.split()) + exit_code)
            return 0
    error = json.loads(compiled.stderr or compiled.stdout)
    description = ""
    for piece in error["text"]:
        if piece["type"] == "break":
            break
        description += piece["content"]
    span = error.get("span")
    place = "位置なし"
    if span:
        # An error in another module, such as a built-in one, names its file.
        in_file = "" if span["filename"] == f"{name}.zum" else f"{span['filename']} の "
        place = f"{in_file}{span['startp']['line']} 行目"
    print(f"{name}: {error['kind']}（{place}）: {first_sentence(description)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
