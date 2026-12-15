#!/usr/bin/env python3
"""標準ライブラリのモジュールの interface（*.zui）が宣言する名前のうち、2つ以上のモジュールが
宣言する名前を、モジュールと行と一緒に出す（issue #232）。

宣言する名前は、行の頭の function、method、typeclass、record、union、case、type、constant の
次の語である。method は型クラスのメソッド、case は union の case で、どちらも取り込める名前である。
文書文字列（\"\"\" で囲んだ行）は読まない。instance は名前を宣言しないので数えない。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261215/issue-232/observations/list-the-names-that-two-modules-of-the-standard-library-both-declare.py standard/src

2つ以上のモジュールが宣言する名前がなければ、「なし」と出す。終了コードは、いつも 0 である。
"""
import collections
import pathlib
import re
import sys

DECLARATION = re.compile(r"^\s*(?:function|method|typeclass|record|union|case|type|constant)\s+([A-Za-z_][A-Za-z0-9_]*)")
MODULE = re.compile(r"^module\s+([A-Za-z0-9_.]+)\s+is")


def declarations_of_one_interface(path: pathlib.Path) -> tuple[str, list[tuple[str, int]]]:
    module, names, inside_docstring = None, [], False
    for number, line in enumerate(path.read_text().splitlines(), start=1):
        if line.count('"""') % 2 == 1:
            inside_docstring = not inside_docstring
            continue
        if inside_docstring or '"""' in line:
            continue
        if module is None and (found := MODULE.match(line)):
            module = found.group(1)
        if found := DECLARATION.match(line):
            names.append((found.group(1), number))
    return module or str(path), names


def main() -> None:
    source = pathlib.Path(sys.argv[1])
    declared_by = collections.defaultdict(list)
    for path in sorted(source.rglob("*.zui")):
        module, names = declarations_of_one_interface(path)
        for name, number in names:
            declared_by[name].append(f"{module}（{path.relative_to(source)}:{number}）")
    shared = {name: places for name, places in declared_by.items() if len(places) > 1}
    if not shared:
        print("なし")
    for name in sorted(shared):
        print(f"{name}: " + "、".join(shared[name]))


main()
