#!/usr/bin/env bash
# 入れ子の5つの形で、clang が既定で受けるいちばん深い入れ子と、そのときの C のバイト数を探す。字下げの issue（#259）の材料である。
#
# 使い方（リポジトリのルートで）:
#   docs/issues/20261208/issue-228/measurements/observe-the-deepest-nesting-that-clang-accepts.sh COMPILER
#
# 最初の行は、clang の版である。その後の1行は、形、clang が受ける最大の深さ、そのときの C のバイト数、1段深い形を断る理由である。
# 深さは、50 段と 400 段の間を、2分して探す。clang の引数は、observe-which-c-compilers-accept-the-c-of-deeply-nested-statements.sh と同じである。
set -uo pipefail
compiler=$(realpath "$1")
generator=$(realpath docs/issues/20261124/issue-177/generate-program-with-many-variables-in-one-function.py)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"

clang_accepts() { # 形 深さ。clang が受ければ 0。zustral が断ったら、そう書いて止まる。
  python3 "$generator" "$1" "$2" > p.zum
  "$compiler" compile p.zum --entrypoint=Test:main --target-type=c --output=p.c > /dev/null || { echo "$1 $2: zustral が断った"; exit 1; }
  clang -fwrapv -w p.c -lm -o p.bin 2> p.err
}

echo "# $(clang --version | head -1)"
for shape in nested-if nested-while nested-for nested-case nested-borrow; do
  accepted=50 refused=400
  clang_accepts "$shape" "$accepted" || { echo "$shape: $accepted 段で、もう断る"; continue; }
  clang_accepts "$shape" "$refused" && { echo "$shape: $refused 段でも通る"; continue; }
  while (( refused - accepted > 1 )); do
    middle=$(( (accepted + refused) / 2 ))
    if clang_accepts "$shape" "$middle"; then accepted=$middle; else refused=$middle; fi
  done
  clang_accepts "$shape" "$accepted"
  bytes=$(stat -c %s p.c)
  clang_accepts "$shape" "$refused"
  echo "$shape	$accepted 段まで通る	$bytes バイト	$refused 段は断る（$(grep -m1 -o 'error: .*' p.err)）"
done
