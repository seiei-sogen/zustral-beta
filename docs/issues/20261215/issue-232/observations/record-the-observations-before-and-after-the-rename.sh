#!/usr/bin/env bash
# 計画の「計画を書く前に試した観察」を、直す前の木と、直した後の木の標準ライブラリで実行して、
# 同じディレクトリの recorded-observations.txt に書く（issue #232）。
#
# 使い方（リポジトリのルートで。先に nix-shell --command 'make' で ./zustral をビルドしておく）:
#   nix-shell --command 'docs/issues/20261215/issue-232/observations/record-the-observations-before-and-after-the-rename.sh [直す前のコミット]'
#
# 直す前の木は、引数のコミット（既定は、このブランチの base の d19e4bc1）を書き出したものである。
# 直した後の木は、HEAD を書き出したものである。HEAD の Standard.Order が、まだ関数 equal を
# 宣言していれば（計画を書いた時）、variants-tried-before-the-plan/ の試作のパッチを当てる。
# テストを先に書く形（単位 1）は、直す前の木に、パッチのうち standard/test/Order.zum だけを当てて試す。
# コンパイラは、どの木にも ./zustral を使う。この issue は、コンパイラを変えない。
# コミットした後の、変更のない木でだけ実行できる。記録が、どのコミットのものかを言えるようにである。
set -uo pipefail
cd "$(dirname "$0")/../../../../.." || exit 2

base=${1:-d19e4bc1}
here=docs/issues/20261215/issue-232/observations
record=$here/recorded-observations.txt
patch=$PWD/$here/variants-tried-before-the-plan/rename-the-function-equal-of-standard-order-to-compare-returns-equal-through-the-generator-of-issue-44.patch
generator=docs/issues/20261201/issue-44/generate-equality-and-order-instances-of-builtin-types.py

changed=$(git status --short | grep -v " $record\$")
if [ -n "$changed" ]; then
  echo "変更のある木では記録しない:" >&2
  echo "$changed" >&2
  exit 2
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for tree in before after tests-only; do
  mkdir "$work/$tree"
  cp zustral "$work/$tree/zustral"
done
git archive "$base" | tar -x -C "$work/before" || exit 2
git archive "$base" | tar -x -C "$work/tests-only" || exit 2
git archive HEAD | tar -x -C "$work/after" || exit 2
(cd "$work/tests-only" && git apply --include=standard/test/Order.zum "$patch") || exit 2
if grep -q 'function equal(' "$work/after/standard/src/Order.zui"; then
  after="HEAD $(git rev-parse --short=8 HEAD) に試作のパッチを当てた木"
  (cd "$work/after" && git apply "$patch") || exit 2
else
  after="HEAD $(git rev-parse --short=8 HEAD) の木"
fi

failed=0
run() { # run <期待する終了コード> <コマンド...>
  local expected=$1; shift
  echo "#### $*" | sed "s|$work/||g"
  "$@" 2>&1 | sed "s|$work/||g"
  local status=${PIPESTATUS[0]}
  echo "#### 終了コード $status（期待 $expected）"
  echo
  [ "$status" -eq "$expected" ] || failed=1
}

# 木の生成スクリプトが、その木の6つのファイルをそのまま書き出すか。写しに書き出して比べる。
generator_reproduces_the_six_files_of() { # <木>
  local copy
  copy=$(mktemp -d -p "$work")
  cp -r "$1/standard" "$copy/standard"
  python3 -I "$1/$generator" "$copy/standard" && diff -r "$1/standard" "$copy/standard" && echo "6つのファイルは、木と同じである"
}

# zustral は、C コンパイラを cc の名前で呼ぶ。<ディレクトリ>の cc を、PATH の先頭に置いて make する。
make_with_the_cc_of() { # <ディレクトリ> <make の引数...>
  local directory=$1; shift
  PATH="$work/$directory:$PATH" make "$@"
}

{
  echo "#### $(date -u +%Y-%m-%d)、コミット $(git rev-parse --short=8 HEAD)、$(uname -sm)、$(cc --version | head -n 1)"
  echo "#### before は $base の木。after は $after。tests-only は $base の木に、パッチの standard/test/Order.zum だけを当てた木。"
  echo
  echo "## 1. issue #44 の生成スクリプトと、標準ライブラリの6つのファイル"
  run 0 generator_reproduces_the_six_files_of "$work/before"
  run 0 generator_reproduces_the_six_files_of "$work/after"
  echo "## 2. 観察の表"
  run 0 python3 "$here/check-the-table-of-observations-of-the-plan.py" --compiler ./zustral --standard "$work/before/standard/src" --column before-the-fix
  run 0 python3 "$here/check-the-table-of-observations-of-the-plan.py" --compiler ./zustral --standard "$work/after/standard/src" --column after-the-fix
  echo "## 3. Standard.Order か Standard.Equality から取り込むソース"
  run 0 python3 -I "$here/list-every-import-of-standard-order-and-standard-equality.py" "$work/before"
  run 0 python3 -I "$here/list-every-import-of-standard-order-and-standard-equality.py" "$work/after"
  echo "## 4. 標準ライブラリの2つ以上のモジュールが宣言する名前"
  run 0 python3 -I "$here/list-the-names-that-two-modules-of-the-standard-library-both-declare.py" "$work/before/standard/src"
  run 0 python3 -I "$here/list-the-names-that-two-modules-of-the-standard-library-both-declare.py" "$work/after/standard/src"
  echo "## 5. テストだけを先に書いた木の、標準ライブラリのビルド"
  run 2 make -C "$work/tests-only/standard"
  echo "## 6. 直した後の木の、標準ライブラリのビルドとテスト"
  run 0 make -C "$work/after/standard"
  run 0 "$work/after/standard/test_bin"
  echo "## 7. ほかの重なる名前の1つ（Standard.Buffer と Standard.String の length）を、両方から取り込む"
  standard="$work/after/standard/src"
  run 255 ./zustral compile "$standard/Box.zui,$standard/Box.zum" "$standard/Buffer.zui,$standard/Buffer.zum" \
    "$standard/String.zui,$standard/String.zum" "$here/program-for-another-shared-name/ImportsLengthFromBufferAndString.zum" \
    --entrypoint=ImportsLengthFromBufferAndString:main --output="$work/length.bin"
  echo "## 8. 直した後の木の標準ライブラリを、clang でビルドしてテストする（macOS の CI は、標準ライブラリをビルドする）"
  if [ -x /usr/bin/clang ]; then
    mkdir "$work/clang-as-cc" "$work/failing-cc"
    printf '#!/bin/sh\nexec /usr/bin/clang "$@"\n' > "$work/clang-as-cc/cc"
    printf '#!/bin/sh\nexit 1\n' > "$work/failing-cc/cc"
    chmod +x "$work/clang-as-cc/cc" "$work/failing-cc/cc"
    run 0 "$work/clang-as-cc/cc" --version
    # 置いた cc が呼ばれていることを、必ず失敗する cc で確かめる。
    run 0 make -C "$work/after/standard" clean
    run 2 make_with_the_cc_of failing-cc -C "$work/after/standard"
    run 0 make_with_the_cc_of clang-as-cc -C "$work/after/standard"
    run 0 "$work/after/standard/test_bin"
  else
    echo "/usr/bin/clang がないので、実行していない"
  fi
} > "$record"

echo "実行したコマンドの数: $(grep -c '^#### 終了コード' "$record")"
if [ "$failed" -ne 0 ]; then echo "期待と違う終了コードがある: $record"; fi
exit "$failed"
