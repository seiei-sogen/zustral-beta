#!/usr/bin/env python3
"""長い、UTF-8 でない引数を断るのにかかる時間を見る。

0xFF だけを並べた引数を1つ渡して、コンパイラを実行する。どのバイトも、エラーの文面で書き換えられる。
書き換えるバイトがいちばん多い形である。長さを 2 倍ずつ伸ばして、経過時間を出す。

見るのは、時間が長さに比例するか、長さの 2 乗に比例するかである。計画の前の試作は、2 乗だった。
長さ 80000 で 10 秒を超えた。比例するなら、どの長さでも、プロセスを起動する時間とほとんど変わらない。
だから、どれかの長さで、いちばん速い回が LIMIT_IN_SECONDS を超えたら、そこで止めて、終了コード 1 で終わる。
限界は、起動の時間の揺れより十分に大きく、2 乗の作りの時間より十分に小さい値にしてある。

いちばん長い引数は、Linux が1つの引数に許す長さ（終端のバイトを含めて 131072 バイト）のすぐ下である。

使い方（リポジトリのルートで）:
    python3 docs/issues/20261208/issue-227/observations/time-the-check-of-a-long-argument-that-is-not-utf-8.py ./zustral
"""
import os
import subprocess
import sys
import time

LENGTHS_OF_THE_ARGUMENT = (16000, 32000, 64000, 128000)
RUNS_OF_EACH_LENGTH = 5
LIMIT_IN_SECONDS = 2.0


def seconds_of_one_run(compiler: str, length: int) -> float:
    started = time.monotonic()
    ran = subprocess.run([compiler.encode(), b"compile", b"\xff" * length], capture_output=True)
    elapsed = time.monotonic() - started
    ran.stderr.decode("utf-8")  # The error output must be UTF-8 for the time to mean anything.
    return elapsed


def main() -> int:
    compiler = os.path.abspath(sys.argv[1])
    print(f"各 {RUNS_OF_EACH_LENGTH} 回。単位はミリ秒。負荷: {os.getloadavg()[0]:.1f}、コア: {os.cpu_count()}")
    for length in LENGTHS_OF_THE_ARGUMENT:
        samples = [seconds_of_one_run(compiler, length) for _ in range(RUNS_OF_EACH_LENGTH)]
        print(f"{length:7d} バイト  いちばん速い回 {min(samples) * 1000:8.0f}  いちばん遅い回 {max(samples) * 1000:8.0f}")
        if min(samples) > LIMIT_IN_SECONDS:
            print(f"NG  いちばん速い回が {LIMIT_IN_SECONDS} 秒を超えた")
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
