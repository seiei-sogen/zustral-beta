#!/usr/bin/env bash
# 事前調査の未解決の問い 4 を確かめる。tools/refactoring/raising-functions.py の正規表現 RAISE の、
# ヘルパーの一覧と名前の後の区切りを、計画の案と同じにすると、出力が変わるかを見る。
#
# 使い方（リポジトリのルートで）:
#   docs/issues/20261215/issue-255/observations/compare-the-raising-functions-with-the-pattern-unchanged-and-with-the-pattern-of-the-plan.sh 一時ディレクトリ
#
# 直す前のコミット（d19e4bc1）の lib/、cli/、tools/refactoring/ を一時ディレクトリに取り出す。
# raising-functions.py は、自分の場所から木の根を決めるので、書き換えた写しも同じディレクトリに置く。
# RAISE に ok_or_raise があるかも出す。measure.sh の正規表現の、文字どおりの写しかを見るためである。
set -uo pipefail
cd "$(dirname "$0")/../../../../.."

work=${1:?使い方: $0 一時ディレクトリ}
tree=$work/tree-of-base
rm -rf "$tree" && mkdir -p "$tree" || exit 2
git archive d19e4bc1 lib cli tools/refactoring | tar -x -C "$tree" || exit 2
tools=$tree/tools/refactoring

python3 - "$tools/raising-functions.py" "$tools/raising-functions-with-the-pattern-of-the-plan.py" <<'PY' || exit 2
import pathlib, sys
text = pathlib.Path(sys.argv[1]).read_text()
for old, new in [
    ("(^|[^_a-zA-Z])(parse|cli|type|linearity|declaration|entrypoint|generic)_error(_at)? ",
     r"(^|[^_a-zA-Z])((parse|cli|type|linearity|declaration|entrypoint|generic|c_compiler)_error|raise)( |$|\()"),
    ("|(^|[^_a-zA-Z])raise |", "|"),
]:
    assert text.count(old) == 1, old
    text = text.replace(old, new)
pathlib.Path(sys.argv[2]).write_text(text)
PY

echo "#### RAISE の行に ok_or_raise がある数: $(grep '^RAISE = ' "$tools/raising-functions.py" | grep -c ok_or_raise)"
python3 "$tools/raising-functions.py" > "$work/raising-functions-before.txt" || exit 2
python3 "$tools/raising-functions-with-the-pattern-of-the-plan.py" > "$work/raising-functions-after.txt" || exit 2
echo "#### そのままの出力の、最初の3行:"
head -n 3 "$work/raising-functions-before.txt"
echo "#### 差（< そのまま、> 計画の案の一覧と区切り）:"
diff "$work/raising-functions-before.txt" "$work/raising-functions-after.txt"
exit 0
