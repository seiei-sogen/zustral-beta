#!/usr/bin/env python3
"""大きいソースのファイルで、UTF-8 の検査が足す時間を見る。

注釈だけを並べた、エラーのないプログラムを、直す前のコンパイラと、直した後のコンパイラで、
型検査だけ行う（`--target-type=tc`）。2つを交互に実行する。経過時間と、コンパイラのプロセスが
使った CPU 時間（利用者とシステムの合計）の、中央値と範囲を出す。差が CPU 時間にも同じだけ出れば、
足された時間は、コンパイラの中の計算である。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261208/issue-227/observations/time-the-check-of-utf-8-on-large-source-files.py 直す前のコンパイラ ./zustral
"""
import os
import pathlib
import resource
import statistics
import subprocess
import sys
import tempfile
import time

RUNS_OF_EACH_COMPILER = 7
LINES = {"ASCII": b"    -- " + b"a" * 72 + b"\n", "日本語": b"    -- " + "売上の集計を行う処理である。".encode() * 2 + b"\n"}
START = b"module body T is\n"
END = b"    function main(): ExitCode is\n        return ExitSuccess();\n    end;\nend module body.\n"


def seconds_of_one_run(compiler: str, work: str) -> tuple[float, float]:
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    start = time.perf_counter()
    ran = subprocess.run([compiler, "compile", "T.zum", "--target-type=tc"], cwd=work, capture_output=True)
    elapsed = time.perf_counter() - start
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    if ran.returncode != 0:
        sys.exit(f"{compiler} が失敗した: {ran.stderr[:300]!r}")
    return elapsed, (after.ru_utime - before.ru_utime) + (after.ru_stime - before.ru_stime)


def milliseconds(samples: list[float]) -> str:
    return f"中央 {statistics.median(samples) * 1000:6.0f}（{min(samples) * 1000:.0f} から {max(samples) * 1000:.0f}）"


def main() -> int:
    compilers = {"直す前": os.path.abspath(sys.argv[1]), "直した後": os.path.abspath(sys.argv[2])}
    print(f"各 {RUNS_OF_EACH_COMPILER} 回、交互に実行。単位はミリ秒。負荷: {os.getloadavg()[0]:.1f}、コア: {os.cpu_count()}")
    for megabytes in (1, 8, 32):
        for kind, line in LINES.items():
            with tempfile.TemporaryDirectory() as work:
                pathlib.Path(work, "T.zum").write_bytes(START + line * (megabytes * 1024 * 1024 // len(line)) + END)
                samples = {name: ([], []) for name in compilers}
                for _ in range(RUNS_OF_EACH_COMPILER):
                    for name, compiler in compilers.items():
                        elapsed, cpu = seconds_of_one_run(compiler, work)
                        samples[name][0].append(elapsed)
                        samples[name][1].append(cpu)
            print(f"{megabytes:2d} MB {kind}")
            for name in compilers:
                print(f"    {name}  経過 {milliseconds(samples[name][0])}  CPU {milliseconds(samples[name][1])}")
            difference = [statistics.median(samples["直した後"][index]) - statistics.median(samples["直す前"][index]) for index in (0, 1)]
            print(f"    中央値の差  経過 {difference[0] * 1000:.0f}  CPU {difference[1] * 1000:.0f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
