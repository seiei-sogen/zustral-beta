#!/usr/bin/env python3
"""直す前と直した後のコンパイラで、リポジトリのすべてのプログラムを実行して比べる。

比べ方は、CI の base との比較（tools/refactoring/equivalence.py）と同じである。ただし、比べる前に、
直す前の記録の中の参照の名前（`<変数>_tmp_ref<n>`）を、直した後の形（`_tmp_ref<n>`）に置き換える。
置き換えた後に違うプログラムが 0 なら、直した後のコンパイラが変えたのは、参照の名前だけである。

ソースに `_tmp_ref` を書いたプログラム（この issue のテスト）は、利用者の変数の名前まで置き換わるので、
別に数える。直す前は止まり、直した後は通るので、違うのが正しい。

使い方（リポジトリのルートで、nix-shell の中で）:
    python3 docs/issues/20261215/issue-250/observations/compare-every-program-with-the-base-after-renaming-the-references.py \
        直す前のコンパイラ 直した後のコンパイラ

置き換える前の比べ方（CI と同じ）で違うプログラムの数も出す。CI は、違いを警告にする。
ソースに `_tmp_ref` を書いていないプログラムで、置き換えた後に違うものがあるか、直した後の C に
直す前の形の名前が残れば、終了コード 1 で終わる。
"""
import hashlib
import pathlib
import re
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "tools" / "refactoring"))
import equivalence  # noqa: E402

NAME_BEFORE_THE_FIX = re.compile(rb"\b[A-Za-z][A-Za-z0-9_]*_tmp_ref(\d+)\b")


def rename_the_references_and_index_again(snapshot: pathlib.Path) -> int:
    renamed_programs = 0
    lines = []
    for row in (snapshot / "index.tsv").read_text().splitlines():
        name = row.split("\t")[0]
        changed = False
        for part in equivalence.FILES:
            path = snapshot / name / part
            data = path.read_bytes()
            renamed = NAME_BEFORE_THE_FIX.sub(rb"_tmp_ref\1", data)
            changed = changed or renamed != data
            path.write_bytes(renamed)
        renamed_programs += changed
        digests = [hashlib.sha256((snapshot / name / part).read_bytes()).hexdigest()[:16] for part in equivalence.FILES]
        lines.append("\t".join([name, *digests]))
    (snapshot / "index.tsv").write_text("\n".join(lines) + "\n")
    return renamed_programs


def differing_programs(before: pathlib.Path, after: pathlib.Path) -> list[str]:
    index_before, index_after = equivalence.read_index(before, False), equivalence.read_index(after, False)
    return sorted(name for name in index_before.keys() | index_after.keys() if index_before.get(name) != index_after.get(name))


def main() -> int:
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    # A test of this issue writes the old form as a name of its own: `009-names/<test>`.
    directories_writing_the_name = sorted({"/".join(path.parent.parts[-2:]) for directory in ("test-programs", "standard", "examples")
                                           for path in (ROOT / directory).rglob("*.zu[im]") if b"_tmp_ref" in path.read_bytes()})
    writes_the_name = lambda program: any(program.endswith(directory) for directory in directories_writing_the_name)
    print(f"ソースに _tmp_ref を書いたディレクトリ: {directories_writing_the_name or 'なし'}")
    with tempfile.TemporaryDirectory() as temporary:
        before, after = pathlib.Path(temporary) / "before", pathlib.Path(temporary) / "after"
        equivalence.snapshot(sys.argv[1], before)
        equivalence.snapshot(sys.argv[2], after)
        print(f"置き換える前（CI と同じ比べ方）に違うプログラム: {len(differing_programs(before, after))}")
        print(f"直す前の記録で、参照の名前を置き換えたプログラム: {rename_the_references_and_index_again(before)}")
        differing = differing_programs(before, after)
        expected = [program for program in differing if writes_the_name(program)]
        unexpected = [program for program in differing if not writes_the_name(program)]
        print(f"置き換えた後に違うプログラムのうち、ソースに _tmp_ref を書いたもの: {expected or 'なし'}")
        print(f"置き換えた後に違うプログラムのうち、そのほか: {unexpected or 'なし'}")
        left_in_after = sorted(str(path.parent.relative_to(after)) for path in after.rglob("out.c")
                               if NAME_BEFORE_THE_FIX.search(path.read_bytes()) and not writes_the_name(str(path.parent)))
        print(f"直した後の C に、直す前の形の名前が残るプログラム: {left_in_after or 'なし'}")
    return 1 if unexpected or left_in_after else 0


if __name__ == "__main__":
    sys.exit(main())
