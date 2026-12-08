#!/usr/bin/env python3
"""時間の記録（タブ区切り）から、計画の表の行を書き出す。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261208/issue-228/measurements/rows-of-the-table-of-compile-times.py RECORD.tsv

記録は、`measure-the-compile-time-of-each-shape-at-each-size.py` の出力である。
1行は、形、コンパイラ、N の並び、N ごとの中央値である。2つ目からの N には、1つ前の N との比が付く。
計画の表の数は、手で写さずに、この出力を貼る。貼った行が記録と合っているかは、
`check-that-lines-quoted-in-the-plan-are-in-the-records.py` が、この出力と比べて確かめる。
"""
import pathlib
import sys


def rows_of(record: pathlib.Path) -> list[str]:
    medians = {}
    for line in record.read_text().splitlines():
        if not line.startswith("#"):
            shape, size, compiler, median, _least, _most, ratio, *_ = line.split("\t")
            medians.setdefault((shape, compiler), []).append((size, median, ratio))
    return [
        f"| `{shape}` | {compiler} | {'、'.join(size for size, _, _ in cells)} | "
        + " | ".join(f"{median} 秒" + (f"（{ratio} 倍）" if ratio else "") for _, median, ratio in cells)
        for (shape, compiler), cells in medians.items()
    ]


if __name__ == "__main__":
    print("\n".join(rows_of(pathlib.Path(sys.argv[1]))))
