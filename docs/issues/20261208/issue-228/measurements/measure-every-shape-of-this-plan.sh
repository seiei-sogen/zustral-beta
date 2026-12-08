#!/usr/bin/env bash
# この計画が測る形と N を、1か所に持つ。計画の表の数は、このスクリプトの出力から来る。
#
# 使い方（リポジトリのルートで）:
#   docs/issues/20261208/issue-228/measurements/measure-every-shape-of-this-plan.sh times LABEL=COMPILER [LABEL=COMPILER]
#   docs/issues/20261208/issue-228/measurements/measure-every-shape-of-this-plan.sh instructions COMPILER
#   docs/issues/20261208/issue-228/measurements/measure-every-shape-of-this-plan.sh times-at-larger-sizes LABEL=COMPILER
#   docs/issues/20261208/issue-228/measurements/measure-every-shape-of-this-plan.sh instructions-at-larger-sizes COMPILER
#   docs/issues/20261208/issue-228/measurements/measure-every-shape-of-this-plan.sh instructions-at-the-largest-size COMPILER
#   docs/issues/20261208/issue-228/measurements/measure-every-shape-of-this-plan.sh instructions-of-many-statements COMPILER
#   docs/issues/20261208/issue-228/measurements/measure-every-shape-of-this-plan.sh instructions-of-declarations-in-an-interface COMPILER
#   docs/issues/20261208/issue-228/measurements/measure-every-shape-of-this-plan.sh standard-library LABEL=COMPILER [LABEL=COMPILER]
#
# times は、利用者 CPU 時間を、コンパイラごとに 5 回、交互に測る。ほかの重い処理を止めてから実行する。
# instructions は、callgrind で命令数を数える。負荷があっても、数は変わらない。
# times-at-larger-sizes と instructions-at-larger-sizes は、直した後のコンパイラ（か試作）だけに使う。
# 直した後は、times の N では時間が短すぎて、伸び方が見えない。直す前のコンパイラは、N の2乗で遅くなるので、この N では測らない。
# instructions-at-the-largest-size は、times-at-larger-sizes のいちばん大きい N で、時間が命令数より速く伸びる形を1つ数える。
# instructions-of-many-statements は、1つの関数に文が並ぶ2つの形を、スタックが溢れる手前の N まで数える。1回に 10 分ほどかかる。
# instructions-of-declarations-in-an-interface は、union と型クラスを、モジュールのインターフェースで宣言した形を数える。
# ほかの形は、どれも、本体だけのモジュールである。
# standard-library は、生成したプログラムではなく、標準ライブラリとそのテスト（`standard/Makefile` の MODULES）を
# C にするまでの利用者 CPU 時間を、同じく 5 回、交互に測る。1行は、コンパイラの名前と、5 回の秒である。
set -euo pipefail
here=$(dirname "$0")
what=$1
shift

compilers=()
for compiler in "$@"; do compilers+=(--compiler "$compiler"); done
measure() { python3 "$here/measure-the-compile-time-of-each-shape-at-each-size.py" "${compilers[@]}" "$@"; }
count() { python3 "$here/count-the-instructions-of-each-shape-at-two-sizes.py" --compiler "$1" --functions 6 --call-sites 4 "${@:2}"; }

case $what in
times)
  measure --shape methods-in-one-instance --shape union-per-type --size 1600 --size 3200 --size 6400
  measure --shape typeclass-per-type --shape instance-per-type --size 400 --size 800 --size 1600
  measure --shape nested-if --shape nested-while --shape nested-for --shape nested-case --shape nested-borrow --size 400 --size 800 --size 1600
  measure --shape variables-in-main --shape function-per-type --size 3200 --size 6400 --size 12800
  ;;
times-at-larger-sizes)
  measure --shape methods-in-one-instance --shape union-per-type --shape typeclass-per-type --size 6400 --size 12800 --size 25600
  measure --shape instance-per-type --size 3200 --size 6400 --size 12800
  ;;
instructions-at-larger-sizes)
  count "$1" methods-in-one-instance:3200:6400 union-per-type:3200:6400 typeclass-per-type:1600:3200 instance-per-type:1600:3200 \
    nested-if:1600:3200 nested-case:800:1600
  ;;
instructions-at-the-largest-size)
  python3 "$here/count-the-instructions-of-each-shape-at-two-sizes.py" --compiler "$1" --functions 12 --call-sites 4 typeclass-per-type:12800:25600
  ;;
instructions)
  count "$1" \
    methods-in-one-instance:1600:3200 union-per-type:1600:3200 typeclass-per-type:400:800 instance-per-type:400:800 \
    nested-if:800:1600 nested-while:800:1600 nested-for:400:800 nested-case:400:800 nested-borrow:800:1600 \
    variables-in-main:1600:3200 function-per-type:1600:3200
  ;;
instructions-of-many-statements)
  python3 "$here/count-the-instructions-of-each-shape-at-two-sizes.py" --compiler "$1" --functions 12 \
    variables-in-main:6400:12800 function-per-type:6400:12800
  ;;
instructions-of-declarations-in-an-interface)
  count "$1" union-per-type-in-interface:1600:3200 typeclass-per-type-in-interface:1600:3200
  ;;
standard-library)
  modules=$(make -s -C standard --eval='print-the-modules: ; @echo $(MODULES)' print-the-modules)
  directory=$(mktemp -d)
  trap 'rm -rf "$directory"' EXIT
  for compiler in "$@"; do echo -n > "$directory/${compiler%%=*}.seconds"; done
  for _ in 1 2 3 4 5; do
    for compiler in "$@"; do
      path=$(realpath "${compiler#*=}")
      ( cd standard && TIMEFORMAT=%U && time "$path" compile $modules --entrypoint=Standard.Test:Main --target-type=c --output="$directory/${compiler%%=*}.c" ) \
        2>> "$directory/${compiler%%=*}.seconds"
    done
  done
  for compiler in "$@"; do
    label=${compiler%%=*}
    cmp -s "$directory/${1%%=*}.c" "$directory/$label.c" && same=same || same=DIFFERENT
    echo "standard-library $label $(tr '\n' ' ' < "$directory/$label.seconds")$(stat -c %s "$directory/$label.c") $same"
  done
  ;;
*)
  echo "times、instructions、times-at-larger-sizes、instructions-at-larger-sizes、instructions-at-the-largest-size、instructions-of-many-statements、instructions-of-declarations-in-an-interface、standard-library のどれかを渡す" >&2
  exit 2
  ;;
esac
