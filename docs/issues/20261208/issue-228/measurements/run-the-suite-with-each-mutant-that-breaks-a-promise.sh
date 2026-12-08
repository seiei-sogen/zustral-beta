#!/usr/bin/env bash
# 約束を破る変異を、直す前のコンパイラ（master の 1504c2cc）に1つずつ入れてビルドし、このブランチのスイートを通して、
# 落ちたテストを書き出す。計画の「単位 1」の表の元である。
# 1504c2cc は、計画の土台の 4c72bb00 に、#227 が入った master である。変異を入れる lib/Env.ml は、2つで同じである。
# スイートには #227 のテストがあるので、#227 の入ったコンパイラに変異を入れる。
#
#   run-the-suite-with-each-mutant-that-breaks-a-promise.sh > before-the-fix/tests-that-fail-when-a-promise-is-broken.txt
#
# リポジトリのどこから実行してもよい。nix-shell の外で実行する（中で nix-shell を呼ぶ）。
# 変異は、一時ディレクトリに作る作業用の木に入れる。このブランチの木は、変えない。
set -euo pipefail
ROOT=$(git -C "$(dirname "$0")" rev-parse --show-toplevel)
COMMIT_BEFORE_THE_FIX=1504c2cc
TREE=$(mktemp -d)
trap 'git -C "$ROOT" worktree remove --force "$TREE"' EXIT
git -C "$ROOT" worktree add --quiet --detach "$TREE" "$COMMIT_BEFORE_THE_FIX"

METHODS='List.rev (List.filter is_method_of_the_typeclass decls.typeclass_methods)'
CASES='List.rev (List.filter is_case_of_the_union decls.union_cases)'
sorted_by_name() { # TYPE FIRST SECOND LIST: the OCaml expression that sorts LIST by name
  echo "List.sort (fun (a: $1) (b: $1) -> compare (ident_string $2.name) (ident_string $3.name)) (${4#List.rev })"
}

suite_with_mutant() { # NAME ORIGINAL MUTATED: both are whole expressions of lib/Env.ml
  local name=$1 original=$2 mutated=$3
  echo "== $name"
  git -C "$TREE" checkout --quiet -- lib
  ORIGINAL=$original MUTATED=$mutated python3 - "$TREE/lib/Env.ml" <<'PY'
import os, pathlib, sys
path = pathlib.Path(sys.argv[1])
source = path.read_text()
if source.count(os.environ["ORIGINAL"]) != 1:
    sys.exit(f"the expression to mutate is not in {path} exactly once: {os.environ['ORIGINAL']}")
path.write_text(source.replace(os.environ["ORIGINAL"], os.environ["MUTATED"]))
PY
  git -C "$TREE" diff --unified=0 -- lib | grep -E '^[-+] ' || true
  (cd "$TREE" && nix-shell --command 'make' > "$TREE/build.log" 2>&1) || { cat "$TREE/build.log" >&2; exit 1; }
  (cd "$ROOT" && ZUSTRAL="$TREE/zustral" nix-shell --command 'python test-programs/runner.py' 2>&1 || true) | grep -a ' FAIL$' || echo "落ちるテストは、ない。"
}

echo "# 約束を破る変異を、$COMMIT_BEFORE_THE_FIX の木に1つずつ入れてビルドし、test-programs/runner.py を通した結果。$(date +%F)。"
echo "# 変異の名前、変異の行（- が元、+ が変異）、落ちたテストの順に並ぶ。スイートの木は $(git -C "$ROOT" rev-parse --short=8 HEAD)。"
suite_with_mutant typeclass-methods-newest-first "$METHODS" "${METHODS#List.rev }"
suite_with_mutant typeclass-methods-by-name-ascending "$METHODS" "$(sorted_by_name typeclass_method_decl a b "$METHODS")"
suite_with_mutant typeclass-methods-by-name-descending "$METHODS" "$(sorted_by_name typeclass_method_decl b a "$METHODS")"
suite_with_mutant union-cases-newest-first "$CASES" "${CASES#List.rev }"
suite_with_mutant union-cases-by-name-ascending "$CASES" "$(sorted_by_name union_case_decl a b "$CASES")"
suite_with_mutant union-cases-by-name-descending "$CASES" "$(sorted_by_name union_case_decl b a "$CASES")"
suite_with_mutant every-instance-is-visible \
  '(module_instances env id) @ instances_imported_by_module' \
  'let _ = instances_imported_by_module in let _ = id in let (Env { instances; _ }) = env in instances'
suite_with_mutant public-instances-of-every-module-are-imported \
  'List.filter is_public (module_instances env id)' \
  'let _ = id in let (Env { instances; _ }) = env in List.filter is_public instances'
