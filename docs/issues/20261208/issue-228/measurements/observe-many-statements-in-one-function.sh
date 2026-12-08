#!/usr/bin/env bash
# 1つの関数に文が多く並ぶ形（issue #228 の4つ目の項目）についての観察を、やり直す。
#
# 使い方（リポジトリのルートで）:
#   docs/issues/20261208/issue-228/measurements/observe-many-statements-in-one-function.sh COMPILER [1] [2] [3] [4]
# 番号を渡すと、その観察だけを行う。渡さなければ、4つとも行う。1 から 3 は、機械の負荷で、結果が変わらない。
# 4 は時間を測るので、ほかの重い処理を止めてから実行する。
#
# 1. 小さいヒープを 32 倍にして（OCAMLRUNPARAM=s=8M）、命令数を数える。小さい GC の回数が減るので、
#    スタックを見る回数（caml_oldify_local_roots）も減る。既定の大きさでの命令数は、
#    measure-every-shape-of-this-plan.sh の instructions-of-many-statements が数える。
# 2. 1つの関数の文を増やして、コンパイラがスタックの溢れで止まる最小の N を、100 の刻みで探す。
#    その後、スタックの上限を 64 MB にして、25,600 個が通るかを見る。
# 3. cachegrind で、命令数、データの参照、キャッシュの外れを、2つの N で数える。
# 4. 小さいヒープを 4 倍（s=1M）と 32 倍（s=8M）にして、利用者 CPU 時間を、既定の大きさと交互に 5 回ずつ測る。
#    文の多い形のほかに、小さいプログラムの例として、標準ライブラリのコンパイルも測る。
set -uo pipefail
here=$(dirname "$0")
compiler=$1
shift
observations=${*:-1 2 3 4}
generator=$here/../../../20261124/issue-177/generate-program-with-many-variables-in-one-function.py
directory=$(mktemp -d)
trap 'rm -rf "$directory"' EXIT

compiles() { # 形 N。通れば 0。スタックの溢れなら 1。ほかの失敗なら、出力を見せて止まる。
  python3 "$generator" "$1" "$2" > "$directory/p.zum"
  "$compiler" compile "$directory/p.zum" --entrypoint=Test:main --target-type=c --output="$directory/p.c" > "$directory/out.txt" 2>&1 && return 0
  grep -q 'Internal compiler error: Stack overflow' "$directory/out.txt" && return 1
  echo "$1 $2: スタックの溢れでない失敗 $(head -c 300 "$directory/out.txt")"; exit 1
}

smallest_size_that_overflows_the_stack() { # 形 通るN 溢れるN
  local shape=$1 passes=$2 overflows=$3 middle
  compiles "$shape" "$passes" || { echo "$shape: $passes 個で、もう溢れる"; return; }
  compiles "$shape" "$overflows" && { echo "$shape: $overflows 個でも通る"; return; }
  while (( overflows - passes > 100 )); do
    middle=$(( (passes + overflows) / 200 * 100 ))
    if compiles "$shape" "$middle"; then passes=$middle; else overflows=$middle; fi
  done
  echo "$shape: $passes 個は通る。$overflows 個は、Internal compiler error: Stack overflow で止まる。"
}

for observation in $observations; do
  case $observation in
  1)
    echo "== 1. 小さいヒープは 8M ワード（OCAMLRUNPARAM=s=8M）。既定は 256k ワード"
    OCAMLRUNPARAM=s=8M python3 "$here/count-the-instructions-of-each-shape-at-two-sizes.py" --compiler "$compiler" --functions 12 \
      variables-in-main:6400:12800 function-per-type:6400:12800
    ;;
  2)
    echo "== 2. スタックの溢れ（スタックの上限は $(ulimit -s) KB）"
    smallest_size_that_overflows_the_stack variables-in-main 12800 25600
    smallest_size_that_overflows_the_stack function-per-type 12800 25600
    echo "== 2. スタックの上限を 65536 KB にする"
    ( ulimit -s 65536; compiles variables-in-main 25600 && echo "variables-in-main: 25600 個が通る。" || echo "variables-in-main: 25600 個は、スタックの溢れで止まる。" )
    ;;
  3)
    echo "== 3. cachegrind（variables-in-main）"
    for size in 3200 6400; do
      python3 "$generator" variables-in-main "$size" > "$directory/p.zum"
      echo "N = $size"
      valgrind --tool=cachegrind --cache-sim=yes --cachegrind-out-file="$directory/cachegrind.out" \
        "$compiler" compile "$directory/p.zum" --entrypoint=Test:main --target-type=c --output="$directory/p.c" 2>&1 \
        | grep -E 'I +refs|D +refs|D1 +misses|LL misses' | sed 's/^==[0-9]*== //'
    done
    ;;
  4)
    echo "== 4. 小さいヒープを大きくしたときの時間（既定は 256k ワード）"
    compilers=("default=$(realpath "$compiler")")
    for words in 1M 8M; do
      printf '#!/bin/sh\nOCAMLRUNPARAM=s=%s exec "%s" "$@"\n' "$words" "$(realpath "$compiler")" > "$directory/minor-heap-$words"
      chmod +x "$directory/minor-heap-$words"
      compilers+=("minor-heap-$words=$directory/minor-heap-$words")
    done
    arguments=()
    for labelled in "${compilers[@]}"; do arguments+=(--compiler "$labelled"); done
    python3 "$here/measure-the-compile-time-of-each-shape-at-each-size.py" "${arguments[@]}" \
      --shape variables-in-main --shape function-per-type --size 3200 --size 6400 --size 12800
    "$here/measure-every-shape-of-this-plan.sh" standard-library "${compilers[@]}"
    ;;
  esac
done
