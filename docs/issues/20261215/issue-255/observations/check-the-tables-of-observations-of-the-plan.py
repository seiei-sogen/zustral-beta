#!/usr/bin/env python3
"""計画の「計画を書く前に試した観察」の3つの表を、measure.sh を実行して確かめる。

表は ../implementation-plan.adoc にある。案ごとに、直す前のコミット（BASE、master の d19e4bc1）の lib/、cli/、
tools/refactoring/ を一時ディレクトリに取り出し、variants-tried-before-the-plan/ のパッチを当てる。だから、直した
後の木で実行しても、同じ結果になる。どの案のパッチかは、下の PATCH_OF_VARIANT が、表の見出しの名前から引く。
結果は、表だけが持つ。

  見本の行の表      行ごとに、案の RAISE_PATTERN を grep -cE で当て、count か skip かを比べる。
                    表の行は、計画の案の samples/raise.tsv にある行でなければならない。表にない見本の行は、
                    どの案でも同じ判定でなければならない。
  数の表            案の木で measure.sh --record を実行し、記録（expected/metrics.tsv）と raise が違うファイル、
                    cli/Os.ml の raise、この木の raise の合計、計画の時点の木の raise の合計を比べる。
                    raise のほかの列が記録と違えば、不一致にする。見本の判定は外して数える
                    （samples/raise.tsv の判定の行を消す）。見本で落ちる案も、数を見るためである。
  計画の時点の木の表  計画の時点の木を、手順ごとに作って、BASE の measure.sh --tree で数え、
                    tools/refactoring/baseline/totals.txt と違う行の名前を比べる。

いまの正規表現の案は、BASE の measure.sh の正規表現を、そのまま変数に移しただけであることも確かめる
（文字列が同じで、記録との比較が match になる）。この木の measure.sh に RAISE_PATTERN があれば、実装した後の
確かめとして、次の3つも確かめる。RAISE_PATTERN が計画の案と同じ文字列であること。この木の samples/raise.tsv の
見本が、計画の案の見本と同じ行であること（見本がなくても --self-test は通るので）。docs/refactoring-plan.md が書く、
計画の時点の木の raise の合計が、計画の案で数えた数であること。

使い方（リポジトリのルートで。nix-shell の中でも外でもよい）:
    python3 docs/issues/20261215/issue-255/observations/check-the-tables-of-observations-of-the-plan.py 一時ディレクトリ

1つでも食い違えば、終了コード 1 で終わる。
"""
import pathlib
import re
import shutil
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[4]
PLAN = HERE.parent / "implementation-plan.adoc"
VARIANTS = HERE / "variants-tried-before-the-plan"
PATCH_OF_VARIANT = {
    "いまの正規表現": "the-pattern-unchanged-in-a-variable-with-the-samples-of-the-column-raise.patch",
    "issue の案": "the-pattern-as-the-issue-proposes-with-c-compiler-and-a-helper-that-ends-at-a-space-or-the-end-of-the-line.patch",
    "計画の案": "the-pattern-as-planned-with-c-compiler-and-a-helper-or-raise-that-ends-at-a-space-a-parenthesis-or-the-end-of-the-line.patch",
    "名前でない文字で切る案": "the-pattern-with-a-helper-or-raise-that-ends-at-any-character-that-is-not-part-of-a-name.patch",
}
BASE = "d19e4bc1"
PLAN_COMMIT = "b3aa759"
# The procedures of the header of measure.sh for the tree of the plan: what is moved from lib/ to cli/.
MOVED_BY_PROCEDURE = {
    "`lib/Cli*.ml` だけを動かす": ["*.ml"],
    "`lib/Cli*.mli` も動かす": ["*.ml", "*.mli"],
}
failed = False


def run(*command: str, cwd: pathlib.Path = ROOT, check: bool = True) -> str:
    done = subprocess.run(command, cwd=cwd, capture_output=True, text=True)
    if check and done.returncode != 0:
        sys.exit(f"{' '.join(command)}: exit {done.returncode}\n{done.stdout}{done.stderr}")
    return done.stdout


def report(ok: bool, label: str, got: str, expected: str) -> None:
    global failed
    failed |= not ok
    print(f"{'ok' if ok else 'NG'}    {label}: {got}" + ("" if ok else f"（表は {expected}）"))


def table(anchor: str) -> list[list[str]]:
    """The rows of the table after `[#anchor`, header first, each a list of its cells."""
    lines = PLAN.read_text().split("\n")
    start = next(i for i, line in enumerate(lines) if line.startswith(f"[#{anchor},"))
    end = next(i for i in range(start + 2, len(lines)) if lines[i] == "|===")
    rows, row = [], []
    for line in lines[start + 2:end]:
        if not line.strip():
            if row:
                rows.append(row)
            row = []
        else:
            row += [cell.strip() for cell in re.split(r"(?<!\\)\|", line)[1:]]
    if row:
        rows.append(row)
    return rows


def literal(cell: str) -> str:
    """`+text+` -> text"""
    match = re.fullmatch(r"`\+(.*)\+`", cell)
    if not match:
        sys.exit(f"not a literal monospace cell: {cell}")
    return match.group(1).strip()


def tree_of_base(work: pathlib.Path, patch: str | None) -> pathlib.Path:
    """lib/, cli/ and tools/refactoring/ of BASE, with the patch of variants-tried-before-the-plan/ applied."""
    tree = work / (patch.removesuffix(".patch") if patch else "base")
    shutil.rmtree(tree, ignore_errors=True)
    tree.mkdir(parents=True)
    archive = subprocess.run(["git", "archive", BASE, "lib", "cli", "tools/refactoring"], cwd=ROOT, capture_output=True, check=True)
    subprocess.run(["tar", "-x", "-C", str(tree)], input=archive.stdout, check=True)
    if patch:
        run("git", "apply", str(VARIANTS / patch), cwd=tree)
    return tree


def raise_pattern(tree: pathlib.Path) -> str:
    return run("bash", "-c", 'eval "$(grep -E "^RAISE_PATTERN\\+?=" measure.sh)"; printf %s "$RAISE_PATTERN"',
               cwd=tree / "tools" / "refactoring")


def verdict(pattern: str, line: str) -> str:
    count = subprocess.run(["grep", "-cE", "--", pattern], input=line + "\n", capture_output=True, text=True).stdout.strip()
    return "count" if count != "0" else "skip"


def samples(tree: pathlib.Path) -> list[tuple[str, str]]:
    rows = (tree / "tools" / "refactoring" / "samples" / "raise.tsv").read_text().split("\n")
    return [(verdict_, line.strip()) for verdict_, line in (row.split("\t", 1) for row in rows if row and not row.startswith("#"))]


def without_the_verdicts_of_the_samples(tree: pathlib.Path) -> None:
    path = tree / "tools" / "refactoring" / "samples" / "raise.tsv"
    path.write_text("".join(row + "\n" for row in path.read_text().split("\n") if row.startswith("#")))


def metrics(text: str) -> dict[str, list[str]]:
    rows = [row.split("\t") for row in text.split("\n")[1:] if row]
    return {row[0]: row[1:] for row in rows}


def without_raise(columns: list[str]) -> list[str]:
    """The columns of a row of metrics.tsv after the file, with raise (the second) left out."""
    return columns[:1] + columns[2:]


def totals(output: str) -> dict[str, str]:
    return dict(line.split(" ", 1) for line in output.split("\n") if line)


def tree_of_the_plan(work: pathlib.Path, moved: list[str]) -> pathlib.Path:
    tree = work / ("tree-of-the-plan-moving-" + "-and-".join(suffix.lstrip("*.") for suffix in moved))
    shutil.rmtree(tree, ignore_errors=True)
    tree.mkdir(parents=True)
    archive = subprocess.run(["git", "archive", PLAN_COMMIT, "lib", "bin"], cwd=ROOT, capture_output=True, check=True)
    subprocess.run(["tar", "-x", "-C", str(tree)], input=archive.stdout, check=True)
    (tree / "cli").mkdir()
    for suffix in moved:
        for path in (tree / "lib").glob("Cli" + suffix):
            path.rename(tree / "cli" / path.name)
    return tree


def main() -> None:
    work = pathlib.Path(sys.argv[1] if len(sys.argv) == 2 else sys.exit(__doc__)).resolve()
    base = tree_of_base(work, None)
    trees = {variant: tree_of_base(work, patch) for variant, patch in PATCH_OF_VARIANT.items()}
    patterns = {variant: raise_pattern(tree) for variant, tree in trees.items()}

    inline = re.search(r"count '(raise_error[^']*)'", run("git", "show", f"{BASE}:tools/refactoring/measure.sh"))
    same = inline is not None and inline.group(1) == patterns["いまの正規表現"]
    report(same, "いまの正規表現の案の RAISE_PATTERN", f"{BASE} の measure.sh の正規表現と{'同じ' if same else '違う'}文字列", "同じ")
    implemented = "RAISE_PATTERN=" in (ROOT / "tools" / "refactoring" / "measure.sh").read_text()
    if implemented:
        same = raise_pattern(ROOT) == patterns["計画の案"]
        report(same, "この木の measure.sh の RAISE_PATTERN", f"計画の案と{'同じ' if same else '違う'}文字列", "同じ")
        # --self-test passes with no sample of raise at all, so the samples themselves are compared.
        same = samples(ROOT) == samples(trees["計画の案"])
        report(same, "この木の samples/raise.tsv の見本", f"計画の案と{'同じ' if same else '違う'}行", "同じ")

    print("\n見本の行の表")
    header, *rows = table("table-of-sample-lines")
    planned_samples = dict((line, verdict_) for verdict_, line in samples(trees["計画の案"]))
    for row in rows:
        line = literal(row[0])
        report(line in planned_samples, f"{line!r} が計画の案の見本にある", str(line in planned_samples), "True")
        for variant, expected in zip(header[1:], row[1:]):
            got = verdict(patterns[variant], line)
            report(got == expected, f"{variant:<12} {line!r}", got, expected)
    in_table = {literal(row[0]) for row in rows}
    for line in planned_samples:
        if line not in in_table:
            verdicts = {verdict(pattern, line) for pattern in patterns.values()}
            report(len(verdicts) == 1, f"表にない見本 {line!r} は、どの案でも同じ判定", "/".join(sorted(verdicts)), "1つの判定")

    print("\n数の表")
    tree_of_plan = tree_of_the_plan(work, MOVED_BY_PROCEDURE["`lib/Cli*.mli` も動かす"])
    recorded = metrics((base / "tools" / "refactoring" / "expected" / "metrics.tsv").read_text())
    header, *rows = table("table-of-counts")
    for row in rows:
        variant = row[0]
        tree = trees[variant]
        without_the_verdicts_of_the_samples(tree)
        measure = str(tree / "tools" / "refactoring" / "measure.sh")
        if variant == "いまの正規表現":
            compared = run(measure, cwd=tree, check=False).strip()
            report(compared == "match metrics.tsv", f"{variant} の、記録との比較", compared, "match metrics.tsv")
        run(measure, "--record", cwd=tree)
        now = metrics((tree / "tools" / "refactoring" / "expected" / "metrics.tsv").read_text())
        other_columns_differ = [f for f in now if f not in recorded or without_raise(now[f]) != without_raise(recorded[f])]
        report(not other_columns_differ and set(now) == set(recorded), f"{variant} の、raise のほかの列とファイルの一覧",
               "記録と同じ" if not other_columns_differ else ", ".join(other_columns_differ), "記録と同じ")
        differing = sorted(f for f in now if now[f][1] != recorded[f][1])
        got = [
            "、".join(f"`{f}`" for f in differing) or "なし",
            now["cli/Os.ml"][1],
            totals(run(measure, "--tree", str(tree), cwd=tree))["raise"],
            totals(run(measure, "--tree", str(tree_of_plan), cwd=tree))["raise"],
        ]
        for name, value, expected in zip(header[1:], got, row[1:]):
            report(value == expected, f"{variant:<12} {name}", value, expected)
        if variant == "計画の案" and implemented:
            cited = re.search(r"計画の時点の木に当てると (\d+) と出る", (ROOT / "docs" / "refactoring-plan.md").read_text())
            cited_total = cited.group(1) if cited else "見つからない"
            report(cited_total == got[3], "docs/refactoring-plan.md の、計画の時点の木の raise", cited_total, got[3])

    print("\n計画の時点の木の表")
    baseline = totals((base / "tools" / "refactoring" / "baseline" / "totals.txt").read_text())
    header, *rows = table("table-of-procedures-for-the-tree-of-the-plan")
    for row in rows:
        tree = tree_of_the_plan(work, MOVED_BY_PROCEDURE[row[0]])
        counted = totals(run(str(base / "tools" / "refactoring" / "measure.sh"), "--tree", str(tree)))
        differing = "、".join(f"`{name}`" for name in baseline if counted.get(name) != baseline[name])
        report(differing == row[1], f"{row[0]} の、baseline/totals.txt と違う行", differing, row[1])

    sys.exit(1 if failed else 0)


main()
