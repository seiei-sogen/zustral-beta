#!/usr/bin/env bash
# 計画の「現状」の観察 1 から 8 を実行し直して、記録の行を出す。記録は recorded-observations.txt にある。
#
# どのディレクトリからでも、nix-shell の外で実行する。シェルには、このスクリプトが入る。
#   docs/issues/20261215/issue-243/observations/record-the-c-compilers-and-the-suite-in-each-shell-before-and-after-the-change.sh
# 「いま」は、変える前のコミット（下の commit_before_the_change）の shell.nix、test-programs/、
# standard/ を、一時ディレクトリに写したものである。「試作」は、その写しに
# variants-tried-before-the-plan/the-whole-change-as-first-tried.patch を当てたものである。
# 実装の後でも、同じ観察を繰り返せる。スイートは写しの中で走らせ、コンパイラは作業ツリーで
# make した ./zustral を使う。作業ツリーの、git が追うファイルは変えない。
#
# C コンパイラの呼び出しは、2026-12-02 のスクリプト（docs/issues/20261202/confirm-defaults-chosen-
# on-behalf-of-owner-in-pr-170-and-after/check-the-evidence-of-every-row-of-the-ledger.sh）と同じ形で
# 数える。gcc という名前のスクリプトを PATH の先頭に置き、呼ばれるたびに1行を書いて、
# C_COMPILER_TO_RUN の C コンパイラを呼ぶ。
#
# 秒は、壁時計の時間である。この機械は、ほかの作業と共有しているので、目安にしかならない。
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../../.." && pwd)
commit_before_the_change=d19e4bc1
patch_of_the_whole_change=$here/variants-tried-before-the-plan/the-whole-change-as-first-tried.patch
patch_of_the_guard_that_runs_the_suite_with_cc_false=$here/variants-tried-before-the-plan/the-guard-runs-the-suite-with-cc-false-and-leaves-failures-txt.patch
argument_that_adds_clang_16=withClang16ForChecksThatCompileCWithClang
cd "$root"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

for tree in before prototype guard-with-cc-false; do
  mkdir "$work/$tree"
  git archive "$commit_before_the_change" shell.nix test-programs standard | tar -x -C "$work/$tree"
done
# 試作のうち、shell.nix と test-programs/ の部分だけを当てる。ほかの部分は、この観察では使わない。
(cd "$work/prototype" && git apply --include=shell.nix --include='test-programs/*' "$patch_of_the_whole_change") ||
  { echo "the patch does not apply to $commit_before_the_change"; exit 2; }
(cd "$work/guard-with-cc-false" && git apply --include=shell.nix --include='test-programs/*' "$patch_of_the_guard_that_runs_the_suite_with_cc_false") ||
  { echo "the patch of the guard does not apply to $commit_before_the_change"; exit 2; }
shell_before=$work/before/shell.nix
shell_of_the_prototype=$work/prototype/shell.nix
with_clang_16=("$shell_of_the_prototype" --arg "$argument_that_adds_clang_16" true)
script_of_the_prototype=test-programs/run-the-end-to-end-suite-with-the-clang-16-of-nix.sh

echo "#### 変える前のコミット $commit_before_the_change。作業ツリーの HEAD $(git rev-parse --short HEAD) でビルドしたコンパイラ。$(date -u +%FT%TZ)。"
nix-shell --command make > "$work/make.log" 2>&1 || { echo "make failed"; cat "$work/make.log"; exit 2; }
export ZUSTRAL=$root/zustral

describe_the_c_compilers='echo "CC=${CC-（ない）}"; for c in cc gcc clang; do if p=$(command -v $c); then echo "$c: $p: $($c --version | head -1)"; else echo "$c: ない"; fi; done'

echo
echo "## 観察 1. シェルごとの C コンパイラ"
echo "### 引数なしのシェル（変える前の shell.nix）"
nix-shell "$shell_before" --command "$describe_the_c_compilers" 2>&1
echo "### 引数を入れたシェル（試作の shell.nix、--arg $argument_that_adds_clang_16 true）"
nix-shell "${with_clang_16[@]}" --command "$describe_the_c_compilers" 2>&1
echo "### 引数の名前を1字間違えたシェル（--arg ${argument_that_adds_clang_16}x true）"
nix-shell "$shell_of_the_prototype" --arg "${argument_that_adds_clang_16}x" true --command "$describe_the_c_compilers" 2>&1
echo "nix-shell の終了コード $?"

echo
echo "## 観察 2. シェルの導出と、入力の閉包の大きさ"
derivation_before=$(nix-instantiate "$shell_before" 2> /dev/null)
derivation_of_the_prototype=$(nix-instantiate "$shell_of_the_prototype" 2> /dev/null)
if [[ $derivation_before == "$derivation_of_the_prototype" ]]; then
  echo "引数なしの導出は、変える前と試作で同じ: $derivation_before"
else
  echo "引数なしの導出が違う: 変える前 $derivation_before、試作 $derivation_of_the_prototype"
fi
echo "引数を入れた導出: $(nix-instantiate "${with_clang_16[@]}" 2> /dev/null)"
closure_in_mebibytes() { # shell.nix と、その引数
  local inputs
  inputs=$(nix-build "$@" -A inputDerivation --no-out-link 2> /dev/null) || { echo "nix-build failed"; return; }
  nix path-info -S "$inputs" | awk '{ print int($2 / 1048576) " MiB" }'
}
echo "入力の閉包。引数なし: $(closure_in_mebibytes "$shell_of_the_prototype")。引数を入れる: $(closure_in_mebibytes "${with_clang_16[@]}")"

mkdir "$work/c-compiler-named-gcc"
cat > "$work/c-compiler-named-gcc/gcc" <<'EOF'
#!/bin/sh
echo call >> "$FILE_THAT_COUNTS_THE_CALLS"
exec "$C_COMPILER_TO_RUN" "$@"
EOF
chmod +x "$work/c-compiler-named-gcc/gcc"

# スイートを1回走らせて、1行で言う。C_COMPILER_TO_RUN は、シェルの中で command -v で引く。
run_the_suite() { # 名前 写し gcc-という名前のスクリプトが呼ぶもの 環境の前置き nix-shell の引数...
  local label=$1 tree=$2 c_compiler_to_run=$3 environment=$4; shift 4
  local calls=$work/calls-of-$label log=$work/suite-$label.log started=$SECONDS
  : > "$calls"
  (cd "$work/$tree" && nix-shell "$@" --command "FILE_THAT_COUNTS_THE_CALLS=$calls C_COMPILER_TO_RUN=\$(command -v $c_compiler_to_run) PATH=$work/c-compiler-named-gcc:\$PATH $environment python3 test-programs/runner.py") > "$log" 2>&1
  echo "$label: 終了コード $?、PASS $(grep -c ' PASS$' "$log")、FAIL $(grep -c ' FAIL$' "$log")、gcc という名前の呼び出し $(wc -l < "$calls") 回、$((SECONDS - started)) 秒"
}

echo
echo "## 観察 3. いまの runner.py で、スイートを C コンパイラごとに走らせる"
run_the_suite before-gcc before gcc env "$shell_before"
run_the_suite before-clang-16-of-nix before clang env "${with_clang_16[@]}"
if [[ -x /usr/bin/clang ]]; then
  echo "（/usr/bin/clang は $(/usr/bin/clang --version | head -1)）"
  run_the_suite before-clang-of-the-system before /usr/bin/clang env "$shell_before"
fi
echo "clang 16 での 020-evaluation-order: PASS $(grep -c '^020-evaluation-order .* PASS$' "$work/suite-before-clang-16-of-nix.log")、FAIL $(grep -c '^020-evaluation-order .* FAIL$' "$work/suite-before-clang-16-of-nix.log")"

echo
echo "## 観察 4. いまの runner.py は、CC を読まない"
run_the_suite before-cc-false before gcc "env CC=false" "$shell_before"

echo
echo "## 観察 5. 試作の runner.py は、CC を読み、なければ gcc を呼ぶ"
run_the_suite prototype-cc-of-nix prototype gcc env "$shell_before"
run_the_suite prototype-without-cc prototype gcc "env -u CC" "$shell_before"
run_the_suite prototype-cc-false prototype gcc "env CC=false" "$shell_before"
# runner.py は、落ちたテストの詳しい報告を、走らせたディレクトリの FAILURES.txt に書く。
echo "CC=false の失敗の理由: $(grep -h '^Reason:' "$work/prototype/FAILURES.txt" | sort | uniq -c | sed 's/^ *//')"
run_the_suite prototype-cc-names-clang-16 prototype clang "env CC=$work/c-compiler-named-gcc/gcc" "${with_clang_16[@]}"
run_the_suite prototype-cc-with-a-flag prototype gcc "env CC='$work/c-compiler-named-gcc/gcc -O2'" "$shell_before"

echo
echo "## 観察 6. 試作の、clang 16 でスイートを走らせるスクリプト"
# 変える前の runner.py で走らせる木。試作のスクリプトだけを足す。
mkdir "$work/before-with-the-script"
cp -r "$work/before/." "$work/before-with-the-script/"
cp "$work/prototype/$script_of_the_prototype" "$work/before-with-the-script/$script_of_the_prototype"
run_the_script() { # 名前 写し nix-shell の引数...
  local label=$1 tree=$2; shift 2
  local tmp_of_the_run=$work/tmp-of-$label
  mkdir "$tmp_of_the_run"
  rm -f "$work/$tree/FAILURES.txt"  # 前の観察が残したもの
  (cd "$work/$tree" && TMPDIR=$tmp_of_the_run nix-shell "$@" --command "$script_of_the_prototype") > "$work/script-$label.log" 2>&1
  echo "$label: 終了コード $?、最後の行「$(tail -1 "$work/script-$label.log")」、1行目「$(head -1 "$work/script-$label.log")」、PASS $(grep -c ' PASS$' "$work/script-$label.log")、FAIL $(grep -c ' FAIL$' "$work/script-$label.log")、TMPDIR に残ったもの $(find "$tmp_of_the_run" -mindepth 1 -maxdepth 1 | wc -l) 個、FAILURES.txt $([[ -e $work/$tree/FAILURES.txt ]] && echo がある || echo はない)"
}
run_the_script prototype-with-clang-16 prototype "${with_clang_16[@]}"
run_the_script prototype-without-the-argument prototype "$shell_of_the_prototype"
run_the_script prototype-with-a-misspelled-argument prototype "$shell_of_the_prototype" --arg "${argument_that_adds_clang_16}x" true
run_the_script runner-before-the-change before-with-the-script "${with_clang_16[@]}"
echo "### 採らなかった見張り（CC=false で 001-trivial を走らせ、失敗することを見る）"
run_the_script guard-with-cc-false guard-with-cc-false "${with_clang_16[@]}"

echo
echo "## 観察 7. clang 16 は、runner.py のフラグに何を言うか"
one_test=test-programs/suites/001-trivial/001-null-program
nix-shell "${with_clang_16[@]}" --command "
  $ZUSTRAL compile $one_test/Test.zum --entrypoint=Test:main --target-type=c --output=$work/one.c
  for c in gcc clang; do
    \$c -fwrapv -Wno-builtin-declaration-mismatch $work/one.c -lm -o $work/one-\$c.bin 2> $work/one-\$c.stderr
    echo \"\$c: 終了コード \$?、stderr \$(wc -l < $work/one-\$c.stderr) 行: \$(head -1 $work/one-\$c.stderr)\"
  done" 2>&1

echo
echo "## 観察 8. コンパイラ自身が呼ぶ cc は、CC に左右されない"
nix-shell "$shell_before" --command "CC=false $ZUSTRAL compile $one_test/Test.zum --entrypoint=Test:main --output=$work/one-by-zustral.bin && echo \"CC=false でも zustral compile は通り、できたものは終了コード \$($work/one-by-zustral.bin; echo \$?) で終わる\"" 2>&1
