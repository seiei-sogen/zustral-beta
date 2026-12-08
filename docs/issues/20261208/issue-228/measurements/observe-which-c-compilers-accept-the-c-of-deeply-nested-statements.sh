#!/usr/bin/env bash
# 入れ子の深い形が書き出す C を、C コンパイラが受けるかを見る。字下げの issue の材料である。
#
# 使い方（リポジトリのルートで、nix-shell の中で）:
#   docs/issues/20261208/issue-228/measurements/observe-which-c-compilers-accept-the-c-of-deeply-nested-statements.sh COMPILER
#
# 最初の行は、C コンパイラの版である。その後の1行は、形、入れ子の深さ、C のバイト数、C コンパイラごとの結果である。gcc の引数は、スイート
# （test-programs/runner.py）と同じである。clang は、パスにあるときだけ試す。
set -euo pipefail
compiler=$(realpath "$1")
generator=$(realpath docs/issues/20261124/issue-177/generate-program-with-many-variables-in-one-function.py)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
for c_compiler in gcc clang; do
  command -v "$c_compiler" > /dev/null && echo "# $("$c_compiler" --version | head -1)"
done
for shape in nested-if nested-case; do
  for depth in 100 200 400 800; do
    python3 "$generator" "$shape" "$depth" > p.zum
    "$compiler" compile p.zum --entrypoint=Test:main --target-type=c --output=p.c > /dev/null
    line="$shape	$depth	$(stat -c %s p.c) バイト"
    for c_compiler in gcc clang; do
      command -v "$c_compiler" > /dev/null || continue
      if "$c_compiler" -fwrapv -w p.c -lm -o p.bin 2> p.err; then
        line+="	$c_compiler: 通る"
      else
        line+="	$c_compiler: 断る（$(grep -m1 -o 'error: .*' p.err)）"
      fi
    done
    echo "$line"
  done
done
