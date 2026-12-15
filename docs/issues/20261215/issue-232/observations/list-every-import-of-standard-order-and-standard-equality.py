#!/usr/bin/env python3
"""木の Zustral のソース（*.zum と *.zui）のうち、Standard.Order か Standard.Equality から
名前を取り込むものを、取り込む名前と一緒に出す（issue #232）。

docs/issues/ と _build/ の下は読まない。前者は作業の記録の中の観察のためのプログラムで、
後者はビルドの写しだからである。

使い方:
    python3 docs/issues/20261215/issue-232/observations/list-every-import-of-standard-order-and-standard-equality.py 木のルート
"""
import pathlib
import re
import sys

IMPORT = re.compile(r"import\s+(Standard\.(?:Order|Equality))\s*\((.*?)\)\s*;", re.DOTALL)
NOT_READ = ("docs/issues/", "_build/")


def main() -> None:
    root = pathlib.Path(sys.argv[1])
    files = [path.relative_to(root).as_posix() for path in root.rglob("*") if path.suffix in (".zum", ".zui")]
    for name in sorted(file for file in files if not file.startswith(NOT_READ)):
        # Some tests are not UTF-8 on purpose (issue #227).
        for module, names in IMPORT.findall((root / name).read_text(errors="replace")):
            imported = ", ".join(" ".join(part.split()) for part in names.split(","))
            print(f"{name}: {module} ({imported})")


main()
