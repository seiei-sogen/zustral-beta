#!/usr/bin/env bash
# インスタンスを試す順を逆にしたコンパイラを、直す前のコンパイラ（4c72bb00）から作り、リポジトリのすべての
# プログラムで、2つのコンパイラの結果（終了コード、書き出す C、標準出力、標準エラー出力）を比べる。
# 計画の「単位 2」の、「順は、結果に現れない」の元である。
#
#   compare-every-program-when-the-instances-are-tried-in-reverse-order.sh > before-the-fix/comparison-of-every-program-when-the-instances-are-tried-in-reverse-order.txt
#
# リポジトリのどこから実行してもよい。nix-shell の外で実行する（中で nix-shell を呼ぶ）。
# 作業用の木は、一時ディレクトリに作る。このブランチの木は、変えない。
set -euo pipefail
ROOT=$(git -C "$(dirname "$0")" rev-parse --show-toplevel)
COMMIT_BEFORE_THE_FIX=4c72bb00
TREE=$(mktemp -d)
SNAPSHOTS=$(mktemp -d)
trap 'git -C "$ROOT" worktree remove --force "$TREE"; rm -rf "$SNAPSHOTS"' EXIT
git -C "$ROOT" worktree add --quiet --detach "$TREE" "$COMMIT_BEFORE_THE_FIX"

snapshot_of_the_tree() { # NAME: builds the compiler of $TREE and runs it over every program of the repository
  (cd "$TREE" && nix-shell --command 'make' > "$TREE/build.log" 2>&1) || { cat "$TREE/build.log" >&2; exit 1; }
  cp "$TREE/zustral" "$SNAPSHOTS/zustral-$1"
  (cd "$ROOT" && nix-shell --command "python3 tools/refactoring/equivalence.py snapshot $SNAPSHOTS/zustral-$1 $SNAPSHOTS/$1" > /dev/null)
}

echo "# インスタンスを試す順を逆にした変異を、$COMMIT_BEFORE_THE_FIX の木に入れて、tools/refactoring/equivalence.py で比べた結果。$(date +%F)。"
echo "# 変異の行（- が元、+ が変異）、比べた結果の順に並ぶ。プログラムの木は $(git -C "$ROOT" rev-parse --short=8 HEAD)。"
snapshot_of_the_tree before
python3 - "$TREE/lib/Env.ml" <<'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
source = path.read_text()
for original, reversed_order in (
    ("  (module_instances env id) @ instances_imported_by_module\n", "  List.rev ((module_instances env id) @ instances_imported_by_module)\n"),
    ("  let (Env { instances; _ }) = env in\n  instances\n", "  let (Env { instances; _ }) = env in\n  List.rev instances\n"),
):
    if source.count(original) != 1:
        sys.exit(f"the lines to mutate are not in {path} exactly once: {original!r}")
    source = source.replace(original, reversed_order)
path.write_text(source)
PY
git -C "$TREE" diff --unified=0 -- lib | grep -E '^[-+] '
snapshot_of_the_tree instances-tried-in-reverse-order
(cd "$ROOT" && nix-shell --command "python3 tools/refactoring/equivalence.py compare $SNAPSHOTS/before $SNAPSHOTS/instances-tried-in-reverse-order")
