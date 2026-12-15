#!/usr/bin/env python3
"""試しのテストを4つ作り、test-programs/runner.py と tools/refactoring/equivalence.py の両方で実行する。

使い方（リポジトリの根で、nix-shell の中で。先に make で ./zustral を作っておく）:
  python3 docs/issues/20261215/issue-242/observations/run-probe-tests-with-the-runner-and-the-equivalence-tool.py

確かめること。
- cli.txt がなければ、runner は Test.zui を読まない（試し 1 と 2）。
- cli.txt で標準ライブラリを根からの相対パスで指すと、runner では通り、equivalence.py
  では読めない。$DIR から指すと、両方で通る（試し 3 と 4）。
- 空の期待ファイルがあると、runner はテストを実行せずに止まる（試し 5。runner 全体が
  止まるので、別の写しで実行する）。

リポジトリの木は変えない。一時ディレクトリに根の写しを作る。写しは、runner.py と
equivalence.py の写しと、試しのスイート1つと、standard と examples へのリンクを持つ。
1行に1つの主張を、ok か NG で出す。NG が1つでもあれば、終了コード 1 で終わる。
"""
import json
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path.cwd()
COMPILER = ROOT / "zustral"
SUITE = "999-probes-of-issue-242"
BODY_THAT_PRINTS = """module body Test is
    function main(): ExitCode is
        printLn("read Test.zum only");
        return ExitSuccess();
    end;
end module body.
"""
BODY_THAT_USES_STANDARD_EQUALITY = """import Standard.Equality (
    equal
);

module body Test is
    function main(): ExitCode is
        let a: Int32 := 1;
        let b: Int32 := 1;
        if equal(&a, &b) then
            printLn("equal");
        end if;
        return ExitSuccess();
    end;
end module body.
"""
FLAGS = "--entrypoint=Test:main --target-type=c --output=$C_PATH --error-format=json"
PROBES = {
    "001-test-zui-with-a-syntax-error-and-no-cli-txt": {
        "Test.zui": "this is not a module interface\n",
        "Test.zum": BODY_THAT_PRINTS,
        "program-stdout.txt": "read Test.zum only\n",
    },
    "002-test-zui-with-a-syntax-error-named-in-cli-txt": {
        "Test.zui": "this is not a module interface\n",
        "Test.zum": BODY_THAT_PRINTS,
        "program-stdout.txt": "read Test.zum only\n",
        "cli.txt": f"./zustral compile $DIR/Test.zui,$DIR/Test.zum {FLAGS}\n",
    },
    "003-standard-library-named-from-the-root-of-the-repository": {
        "Test.zum": BODY_THAT_USES_STANDARD_EQUALITY,
        "program-stdout.txt": "equal\n",
        "cli.txt": f"./zustral compile standard/src/Equality.zui,standard/src/Equality.zum $DIR/Test.zum {FLAGS}\n",
    },
    "004-standard-library-named-from-dir": {
        "Test.zum": BODY_THAT_USES_STANDARD_EQUALITY,
        "program-stdout.txt": "equal\n",
        "cli.txt": "./zustral compile $DIR/../../../../standard/src/Equality.zui,$DIR/../../../../standard/src/Equality.zum"
        f" $DIR/Test.zum {FLAGS}\n",
    },
}

EMPTY_EXPECTED_FILE = {
    "005-empty-program-stdout-txt": {
        "Test.zum": BODY_THAT_PRINTS,
        "program-stdout.txt": "",
    },
}

failed = False


def claim(holds: bool, text: str, detail: str = "") -> None:
    global failed
    failed = failed or not holds
    print(f"{'ok' if holds else 'NG'}    {text}" + (f"  [{detail}]" if detail else ""))


def build_copy_of_the_root(copy: pathlib.Path, probes: dict[str, dict[str, str]]) -> None:
    (copy / "test-programs").mkdir()
    shutil.copy(ROOT / "test-programs" / "runner.py", copy / "test-programs")
    (copy / "tools" / "refactoring").mkdir(parents=True)
    shutil.copy(ROOT / "tools" / "refactoring" / "equivalence.py", copy / "tools" / "refactoring")
    (copy / "standard").symlink_to(ROOT / "standard")
    (copy / "examples").symlink_to(ROOT / "examples")
    for test, files in probes.items():
        directory = copy / "test-programs" / "suites" / SUITE / test
        directory.mkdir(parents=True)
        for name, text in files.items():
            (directory / name).write_text(text)


def run_the_runner(copy: pathlib.Path) -> subprocess.CompletedProcess:
    environment = {**os.environ, "ZUSTRAL": str(COMPILER)}
    return subprocess.run(["python3", "test-programs/runner.py"], cwd=copy, env=environment, capture_output=True, text=True)


def runner_results(copy: pathlib.Path) -> tuple[dict[str, str], str]:
    done = run_the_runner(copy)
    results = {}
    for line in done.stdout.splitlines():
        words = line.split()
        if len(words) == 3 and words[0] == SUITE:
            results[words[1]] = words[2]
    failures = copy / "FAILURES.txt"
    return results, failures.read_text() if failures.exists() else ""


def summary_of_the_error(stderr: str) -> str:
    """種類、説明の文、位置のファイルを、1行にする。コンパイラは --error-format=json で書く。"""
    if not stderr.strip():
        return ""
    error = json.loads(stderr)
    text = "".join(part.get("content", " ") for part in error["text"])
    filename = (error["span"] or {}).get("filename", "位置なし")
    return f"{error['kind']}: {text}（{filename}）"


def equivalence_results(copy: pathlib.Path) -> dict[str, tuple[str, str]]:
    snapshot = copy / "snapshot"
    environment = {**os.environ, "ZUSTRAL_EQUIVALENCE_ONLY": SUITE}
    subprocess.run(
        ["python3", "tools/refactoring/equivalence.py", "snapshot", str(COMPILER), str(snapshot)],
        cwd=copy,
        env=environment,
        capture_output=True,
        check=True,
    )
    results = {}
    for test in PROBES:
        recorded = snapshot / "suites" / SUITE / test
        results[test] = ((recorded / "exit").read_text().strip(), summary_of_the_error((recorded / "stderr").read_text()))
    return results


with tempfile.TemporaryDirectory(prefix="issue-242-probes-") as temporary:
    copy = pathlib.Path(temporary)
    build_copy_of_the_root(copy, PROBES)
    runner, failures = runner_results(copy)
    equivalence = equivalence_results(copy)

with tempfile.TemporaryDirectory(prefix="issue-242-probes-") as temporary:
    copy = pathlib.Path(temporary)
    build_copy_of_the_root(copy, EMPTY_EXPECTED_FILE)
    stopped = run_the_runner(copy)

for test in PROBES:
    print(f"#     {test}: runner {runner.get(test, '結果なし')}、equivalence.py の終了コード {equivalence[test][0]}、エラー {equivalence[test][1] or 'なし'}")

claim(runner.get("001-test-zui-with-a-syntax-error-and-no-cli-txt") == "PASS", "試し 1。cli.txt がなければ、構文の誤った Test.zui を置いても、runner で通る（Test.zui を読まない）")
claim(
    runner.get("002-test-zui-with-a-syntax-error-named-in-cli-txt") == "FAIL"
    and "Reason: Zustral compilation failed, but was expected to succeed." in failures
    and equivalence["002-test-zui-with-a-syntax-error-named-in-cli-txt"][1].endswith("Test.zui）"),
    "試し 2。同じ Test.zui を cli.txt で名指すと、runner でコンパイルが失敗する。エラーの位置は Test.zui である",
    equivalence["002-test-zui-with-a-syntax-error-named-in-cli-txt"][1],
)
claim(runner.get("003-standard-library-named-from-the-root-of-the-repository") == "PASS", "試し 3。標準ライブラリを根からの相対パスで指す cli.txt は、runner で通る")
claim(
    equivalence["003-standard-library-named-from-the-root-of-the-repository"][0] != "0"
    and "Failed to read file standard/src/" in equivalence["003-standard-library-named-from-the-root-of-the-repository"][1],
    "試し 3。同じ cli.txt は、equivalence.py では、標準ライブラリのファイルを読めずに失敗する",
    equivalence["003-standard-library-named-from-the-root-of-the-repository"][1],
)
claim(runner.get("004-standard-library-named-from-dir") == "PASS", "試し 4。標準ライブラリを $DIR/../../../../ から指す cli.txt は、runner で通る")
claim(equivalence["004-standard-library-named-from-dir"][0] == "0", "試し 4。同じ cli.txt は、equivalence.py でもコンパイルが通る")
last_line = (stopped.stdout + stopped.stderr).strip().splitlines()[-1]
claim(
    stopped.returncode != 0 and "Running..." not in stopped.stdout and "is empty" in last_line,
    "試し 5。空の program-stdout.txt があると、runner はテストを実行する前に、エラーで止まる",
    f"終了コード {stopped.returncode}、最後の行 {last_line}",
)

sys.exit(1 if failed else 0)
