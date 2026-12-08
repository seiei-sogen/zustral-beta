#!/usr/bin/env python3
"""形ごとに、2つの N でコンパイルの命令数を callgrind で数え、伸びている関数を並べる。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261208/issue-228/measurements/count-the-instructions-of-each-shape-at-two-sizes.py \\
        --compiler ./zustral union-per-type:1600:3200 nested-if:800:1600 [--functions 8] [--call-sites 5]

命令数は、機械の負荷で変わらない。時間と違って、1回数えれば足りる。valgrind が要る。
形ごとに、2つの N の命令数の合計と、その比を書く。続けて、大きい方の N で命令数の多い関数を、
多い順に並べる。関数ごとの数は、その関数自身の命令数で、呼び出し先を含まない。
関数の行は、全体に占める割合、小さい方の N との比、関数の名前である。
N を2倍にして比が 4 に近い関数は、N の2乗で伸びている。

`--call-sites P` を付けると、大きい方の N について、`lib/` のソースの行のうち、その行からの呼び出しが
全体の P% 以上の命令数を占めるものも書く。こちらの数は、呼び出し先を含む。誰が呼んでいるかが分かる。
自分を呼び直す関数の中の行は、数が重なるので、100% を超えることがある。コンパイラは、手元で
ビルドしたものを渡す。callgrind が、ビルドした場所のソースを読むからである。
"""
import argparse
import concurrent.futures
import os
import pathlib
import re
import subprocess
import sys
import tempfile

GENERATOR = pathlib.Path(__file__).parents[3] / "20261124/issue-177/generate-program-with-many-variables-in-one-function.py"
COST_AND_FUNCTION = re.compile(r"^\s*([\d,]+) \([\d. ]+%\)\s+(\S+)")
COST_OF_CALL = re.compile(r"^\s*[\d,]+ \(\s*([\d.]+)%\)\s+=> \S*?(\w+)(?:_\d+)?(?:'2)? \(")
COST_AND_SOURCE = re.compile(r"^\s*(?:[\d,]+|\.)\s+(?:\(\s*[\d.]+%\)\s+)?(\S.*)")
FILES_WHOSE_CALL_SITES_ARE_NOT_SHOWN = ("Parser.ml", "Outcome.ml", "Compiler.ml")


def short_name(symbol: str) -> str:
    return re.sub(r"_\d+('2)?$|'2$", "", re.sub(r"^.*:", "", symbol)).replace("camlZustral_core__", "").replace("camlStdlib__", "Stdlib.").replace("$40", "@")


def call_sites_of(annotated: str, least_percent: float) -> list[str]:
    """`lib/` のソースの行のうち、その行からの呼び出しが `least_percent` 以上を占めるもの。割合の大きい順。"""
    sites, file, source = {}, "", ""
    for line in annotated.splitlines():
        if line.startswith("-- Auto-annotated source: "):
            file = line.rsplit("/", 1)[-1] if "/lib/" in line else ""
        elif (call := COST_OF_CALL.match(line)) and file and file not in FILES_WHOSE_CALL_SITES_ARE_NOT_SHOWN:
            if float(call.group(1)) >= least_percent:
                sites.setdefault((file, source), float(call.group(1)))
        elif file and (found := COST_AND_SOURCE.match(line)):
            source = found.group(1).strip()[:90]
    return [f"\t{percent:6.2f}%\t{file}: {source}" for (file, source), percent in sorted(sites.items(), key=lambda site: -site[1])]


def instructions_by_function(compiler: str, shape: str, size: int, directory: str, least_percent_of_call_site: float | None) -> dict:
    """関数の名前から、その関数自身の命令数への表。合計は `PROGRAM`、呼び出しの行の一覧は `CALL SITES` という名前で入る。"""
    stem = pathlib.Path(directory, f"{shape}-{size}")
    modules = f"{stem}.zum"
    stem.with_suffix(".zum").write_bytes(subprocess.run([sys.executable, str(GENERATOR), shape, str(size)], check=True, capture_output=True).stdout)
    if shape.endswith("-in-interface"):
        modules = f"{stem}.zui,{stem}.zum"
        stem.with_suffix(".zui").write_bytes(subprocess.run([sys.executable, str(GENERATOR), shape, str(size), "interface"], check=True, capture_output=True).stdout)
    subprocess.run(["valgrind", "--tool=callgrind", f"--callgrind-out-file={stem}.callgrind", compiler, "compile", modules,
                    "--entrypoint=Test:main", "--target-type=c", f"--output={stem}.c"], check=True, capture_output=True)
    stem.with_suffix(".c").unlink()
    annotated = subprocess.run(["callgrind_annotate", "--threshold=100", f"{stem}.callgrind"], check=True, capture_output=True, text=True).stdout
    counts = {"CALL SITES": call_sites_of(annotated, least_percent_of_call_site) if least_percent_of_call_site is not None else []}
    for line in annotated.split("-- Auto-annotated source")[0].splitlines():
        found = COST_AND_FUNCTION.match(line)
        if found:
            name = short_name(found.group(2))
            counts[name] = counts.get(name, 0) + int(found.group(1).replace(",", ""))
    return counts


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", required=True)
    parser.add_argument("--functions", type=int, default=8)
    parser.add_argument("--call-sites", type=float, metavar="PERCENT")
    parser.add_argument("shape_and_two_sizes", nargs="+", metavar="SHAPE:N:2N")
    arguments = parser.parse_args()
    runs = [(shape, int(size)) for shape, *sizes in (text.split(":") for text in arguments.shape_and_two_sizes) for size in sizes]
    with tempfile.TemporaryDirectory() as directory, concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        counted = dict(zip(runs, pool.map(lambda run: instructions_by_function(arguments.compiler, *run, directory, arguments.call_sites), runs)))
    for text in arguments.shape_and_two_sizes:
        shape, small, large = text.split(":")
        at_small, at_large = counted[(shape, int(small))], counted[(shape, int(large))]
        print(f"{shape}\t{small}: {at_small['PROGRAM']:,}\t{large}: {at_large['PROGRAM']:,}\t比 {at_large['PROGRAM'] / at_small['PROGRAM']:.2f}")
        functions = sorted((name for name in at_large if name not in ("PROGRAM", "CALL SITES")), key=at_large.get, reverse=True)[:arguments.functions]
        for name in functions:
            ratio = f"{at_large[name] / at_small[name]:.2f}" if at_small.get(name) else "-"
            print(f"\t{100 * at_large[name] / at_large['PROGRAM']:5.2f}%\t比 {ratio}\t{name}")
        print("\n".join(at_large["CALL SITES"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
