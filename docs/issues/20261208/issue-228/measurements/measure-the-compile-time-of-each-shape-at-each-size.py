#!/usr/bin/env python3
"""形と N ごとに、コンパイル全体の利用者 CPU 時間を測って、タブ区切りで書き出す。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261208/issue-228/measurements/measure-the-compile-time-of-each-shape-at-each-size.py \\
        --compiler before=/path/to/zustral-before --compiler after=./zustral \\
        --shape union-per-type --shape nested-if --size 800 --size 1600 --size 3200 [--runs 5]

プログラムは、issue #177 の生成器（`generate-program-with-many-variables-in-one-function.py`）が書き出す。
1回の測定は、`zustral compile p.zum --entrypoint=Test:main --target-type=c --output=p.c` である。
コンパイラを2つ以上渡すと、1回ごとに交互に実行する。機械の負荷が、どちらにも同じようにかかる。

1行は、形、N、コンパイラ、中央値、最小、最大、1つ前の N の中央値との比、書いた C のバイト数、
最初のコンパイラが書いた C と同じか（`same`、`DIFFERENT`）である。時間の単位は秒である。
コンパイラが 0 以外で終わった回があれば、中央値の代わりに `exit=<終了コード>` を書く。
"""
import argparse
import os
import pathlib
import statistics
import subprocess
import sys
import tempfile

GENERATOR = pathlib.Path(__file__).parents[3] / "20261124/issue-177/generate-program-with-many-variables-in-one-function.py"

def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", action="append", required=True, metavar="LABEL=PATH")
    parser.add_argument("--shape", action="append", required=True)
    parser.add_argument("--size", action="append", required=True, type=int)
    parser.add_argument("--runs", type=int, default=5)
    arguments = parser.parse_args()
    compilers = [tuple(compiler.split("=", 1)) for compiler in arguments.compiler]
    print(f"# load average before: {os.getloadavg()[0]:.2f}、コア {os.cpu_count()}、{arguments.runs} 回", flush=True)
    with tempfile.TemporaryDirectory() as directory:
        source = pathlib.Path(directory, "p.zum")
        interface = pathlib.Path(directory, "p.zui")
        for shape in arguments.shape:
            modules = f"{interface},{source}" if shape.endswith("-in-interface") else str(source)
            median_of_the_size_before = {}
            for size in arguments.size:
                source.write_bytes(subprocess.run([sys.executable, str(GENERATOR), shape, str(size)], check=True, capture_output=True).stdout)
                if shape.endswith("-in-interface"):
                    interface.write_bytes(subprocess.run([sys.executable, str(GENERATOR), shape, str(size), "interface"], check=True, capture_output=True).stdout)
                seconds = {label: [] for label, _ in compilers}
                exit_codes = {label: set() for label, _ in compilers}
                for _ in range(arguments.runs):
                    for label, path in compilers:
                        output = pathlib.Path(directory, f"{label}.c")
                        output.unlink(missing_ok=True)
                        user, status = measured_compilation(path, modules, output)
                        seconds[label].append(user)
                        exit_codes[label].add(status)
                first_c = pathlib.Path(directory, f"{compilers[0][0]}.c")
                for label, _ in compilers:
                    c = pathlib.Path(directory, f"{label}.c")
                    c_bytes = c.read_bytes() if c.exists() else b""
                    if exit_codes[label] != {0}:
                        print(shape, size, label, f"exit={sorted(exit_codes[label])}", "", "", "", len(c_bytes), "", sep="\t", flush=True)
                        continue
                    median = statistics.median(seconds[label])
                    before = median_of_the_size_before.get(label)
                    same = "same" if first_c.exists() and c_bytes == first_c.read_bytes() else "DIFFERENT"
                    print(shape, size, label, f"{median:.3f}", f"{min(seconds[label]):.3f}", f"{max(seconds[label]):.3f}",
                          f"{median / before:.2f}" if before else "", len(c_bytes), same, sep="\t", flush=True)
                    median_of_the_size_before[label] = median
    print(f"# load average after: {os.getloadavg()[0]:.2f}")
    return 0


def measured_compilation(compiler: str, modules: str, output: pathlib.Path) -> tuple[float, int]:
    """コンパイルを1回実行して、利用者 CPU 時間（秒）と終了コードを返す。シグナルで終わったら、終了コードは負の数である。

    `modules` は、コンパイラに渡すモジュールである。本体だけなら `p.zum`、インターフェースがあれば `p.zui,p.zum` である。
    """
    process = subprocess.Popen([compiler, "compile", modules, "--entrypoint=Test:main", "--target-type=c", f"--output={output}"],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    _, status, usage = os.wait4(process.pid, 0)
    process.returncode = os.waitstatus_to_exitcode(status)
    return usage.ru_utime, process.returncode


if __name__ == "__main__":
    sys.exit(main())
