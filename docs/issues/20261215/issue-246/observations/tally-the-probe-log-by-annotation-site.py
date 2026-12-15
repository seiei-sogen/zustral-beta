#!/usr/bin/env python3
"""探りのコンパイラが書いた記録を、型注釈の場所ごとに数えて、計画の主張と比べる。

記録は、variants-tried-before-the-plan/ の探りのパッチを当てたコンパイラが、
環境変数 ZUSTRAL_PROBE_TCAST_LOG の指すファイルに書いた行である。1行は
「場所<TAB>ファイル:行<TAB>TCast か no TCast」である。

計画の主張は2つある。どちらかが崩れれば、終了コード 1 で終わる。

1. `for` の範囲（for bound）の式は、どれも TCast でない。これは、範囲の式の一番外を利用者が
   `e : T` にしたプログラムが、スイートにないことにもよる。そういうプログラムが足されれば、この主張は崩れる
   （計画の観察 1 の ForWithBoundsTheUserAnnotatesAsIndex）。
2. 型注釈の3つの場所（e : T、let、assignment）は、どれも、スイートのプログラムで TCast を作る。

使い方:
    python3 docs/issues/20261215/issue-246/observations/tally-the-probe-log-by-annotation-site.py 記録のファイル
"""
import collections
import pathlib
import sys

PLACES_THAT_ANNOTATE = ["e : T", "let", "assignment"]


def where_the_file_belongs(file: str) -> str:
    return "組み込みモジュール" if file.startswith("lib/builtin/") else "スイートのプログラム"


def main() -> int:
    counts: collections.Counter[tuple[str, str, str]] = collections.Counter()
    for line in pathlib.Path(sys.argv[1]).read_text().splitlines():
        site, where, result = line.split("\t")
        counts[(where_the_file_belongs(where.rsplit(":", 1)[0]), site, result)] += 1
    for (belongs, site, result), count in sorted(counts.items()):
        print(f"{belongs}\t{site}\t{result}\t{count}")
    broken = []
    for_bounds_with_a_tcast = sum(count for (_, site, result), count in counts.items()
                                  if site == "for bound" and result == "TCast")
    if for_bounds_with_a_tcast:
        broken.append(f"for bound で TCast が {for_bounds_with_a_tcast} 件ある")
    for site in PLACES_THAT_ANNOTATE:
        if not counts[("スイートのプログラム", site, "TCast")]:
            broken.append(f"{site} は、スイートのプログラムで TCast を作っていない")
    print("主張と合う" if not broken else "主張と合わない: " + "、".join(broken))
    return 1 if broken else 0


if __name__ == "__main__":
    sys.exit(main())
