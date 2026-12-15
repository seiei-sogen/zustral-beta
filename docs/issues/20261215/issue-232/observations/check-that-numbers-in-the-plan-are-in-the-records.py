#!/usr/bin/env python3
"""計画が記録から写した数と版を、記録と突き合わせる（issue #232）。

記録は、同じディレクトリの recorded-observations.txt（record-the-observations-before-and-after-the-rename.sh
の出力）と、ci-checks-and-equivalence-on-the-prototype-tree.txt である。
1つでも合わなければ、終了コード 1 で終わる。

使い方（どこからでも）:
    python3 docs/issues/20261215/issue-232/observations/check-that-numbers-in-the-plan-are-in-the-records.py
"""
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
PLAN = (HERE.parent / "implementation-plan.adoc").read_text()
RECORD = (HERE / "recorded-observations.txt").read_text()
CI = (HERE / "ci-checks-and-equivalence-on-the-prototype-tree.txt").read_text()


def checks() -> list[tuple[str, bool]]:
    run_every = CI.split("#### tools/refactoring/run-every-ci-check-locally.sh")[1].split("####")[0]
    checks_ok = len(re.findall(r"^ok {4}\S", run_every, re.M))
    checks_failed = len(re.findall(r"^FAIL", run_every, re.M))
    differing = re.search(r"equivalence with d19e4bc1: programs \d+, differing (\d+)", CI)
    gcc = re.search(r"gcc \(GCC\) (\S+)", RECORD.splitlines()[0])
    clang = re.search(r"clang version (\S+)", RECORD)
    return [
        (f"14 個の検査: 記録の ok は {checks_ok} 個、FAIL は {checks_failed} 個", checks_ok == 14 and checks_failed == 0 and "14 個とも `ok`" in PLAN),
        (f"base との比較: 記録の違うプログラムは {differing and differing.group(1)} 本", differing is not None and f"違うプログラムは {differing.group(1)} 本" in PLAN),
        (f"gcc の版: 記録は {gcc and gcc.group(1)}", gcc is not None and f"gcc {gcc.group(1)}" in PLAN),
        (f"clang の版: 記録は {clang and clang.group(1)}", clang is not None and f"clang {clang.group(1)}" in PLAN),
        ("記録の終了コードは、どれも期待のとおり", all(actual == expected for actual, expected in re.findall(r"^#### 終了コード (\d+)（期待 (\d+)）", RECORD, re.M))),
    ]


def main() -> int:
    results = checks()
    for claim, holds in results:
        print(("ok    " if holds else "NG    ") + claim)
    return 0 if all(holds for _, holds in results) else 1


if __name__ == "__main__":
    sys.exit(main())
