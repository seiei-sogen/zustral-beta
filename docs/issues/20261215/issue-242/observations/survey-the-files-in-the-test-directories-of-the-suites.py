#!/usr/bin/env python3
"""計画の「現状」の観察のうち、スイートのファイルを読むだけで確かめられるものを、1行ずつ確かめる。

使い方（リポジトリの根で）:
  python3 docs/issues/20261215/issue-242/observations/survey-the-files-in-the-test-directories-of-the-suites.py

1行に1つの主張を、ok か NG で出す。数は、主張の後ろに、その時の値として出す。
NG が1つでもあれば、終了コード 1 で終わる。
"""
import json
import pathlib
import re
import subprocess
import sys

SUITES = pathlib.Path("test-programs/suites")
TEMPLATE = pathlib.Path("test-programs/test-template")
EXPECTED_FILES = ("zustral-stderr.txt", "program-stdout.txt", "program-stderr.txt")
CONTROL_FILES = (*EXPECTED_FILES, "cli.txt")
COMPILE_FLAGS = ("--entrypoint=", "--target-type=", "--output=", "--error-format=")

failed = False


def claim(holds: bool, text: str, detail: str = "") -> None:
    global failed
    failed = failed or not holds
    print(f"{'ok' if holds else 'NG'}    {text}" + (f"  [{detail}]" if detail else ""))


tests = sorted(p for p in SUITES.glob("*/*") if p.is_dir())
names_in = {t: {f.name for f in t.iterdir()} for t in tests}
cli_of = {t: (t / "cli.txt").read_text() for t in tests if (t / "cli.txt").exists()}
print(f"テストのディレクトリ {len(tests)} 個、cli.txt {len(cli_of)} 個")

wrong_names = [str(t / n) for t in tests for n in names_in[t] if n in ("output.txt", "error.txt")]
claim(not wrong_names, "スイートに output.txt と error.txt という名前のファイルはない", ", ".join(wrong_names))

others = sorted(
    str(t / n)
    for t in tests
    for n in names_in[t]
    if not n.endswith((".zum", ".zui")) and n not in (*CONTROL_FILES, "README.md")
)
claim(
    others == ["test-programs/suites/008-typeclasses/015-foreign-tc-local-type/README copy.md"],
    "テストのディレクトリのファイルは、ソース、runner が読む4つの名前、README.md のどれかである。例外は README copy.md の1つだけである",
    ", ".join(others),
)

unnamed_sources = [
    str(t / n)
    for t in tests
    for n in sorted(names_in[t])
    if n.endswith((".zum", ".zui")) and n != "Test.zum" and f"$DIR/{n}" not in cli_of.get(t, "")
]
claim(not unnamed_sources, "Test.zum のほかのソース（Test.zui を含む）は、どれもそのテストの cli.txt が $DIR/名前 で名指している", ", ".join(unnamed_sources))

with_interface = [t for t in tests if "Test.zui" in names_in[t]]
claim(bool(with_interface) and all(t in cli_of for t in with_interface), "Test.zui を持つテストは、どれも cli.txt を持つ", f"Test.zui を持つテスト {len(with_interface)} 個")

lines_not_one = [str(t) for t, text in cli_of.items() if "\n" in text.strip()]
claim(not lines_not_one, "cli.txt は、どれも1行である", ", ".join(lines_not_one))

first_word_not_compiler = [str(t) for t, text in cli_of.items() if text.strip().split(" ")[0] != "./zustral"]
claim(not first_word_not_compiler, "cli.txt は、どれも最初の語が ./zustral である", ", ".join(first_word_not_compiler))

without_json = [str(t) for t, text in cli_of.items() if "--error-format=json" not in text.split()]
claim(not without_json, "cli.txt は、どれも --error-format=json を含む", ", ".join(without_json))

without_c_path = [str(t) for t, text in cli_of.items() if "--output=$C_PATH" not in text.split()]
claim(not without_c_path, "cli.txt は、どれも --output=$C_PATH を含む", ", ".join(without_c_path))

paths_not_from_dir = [
    f"{t}: {word}"
    for t, text in cli_of.items()
    for word in text.strip().split(" ")[2:]
    if not word.startswith(COMPILE_FLAGS) and not all(part.startswith("$DIR/") for part in word.split(","))
]
claim(not paths_not_from_dir, "cli.txt のパスの語は、どれも $DIR/ で始まる", ", ".join(paths_not_from_dir))

outside_the_test = sorted({t.name for t, text in cli_of.items() if "$DIR/../" in text})
claim(bool(outside_the_test), "テストのディレクトリの外を $DIR/../ で指す cli.txt がある", ", ".join(outside_the_test))

not_json = []
for t in tests:
    if "zustral-stderr.txt" in names_in[t]:
        try:
            json.loads((t / "zustral-stderr.txt").read_text())
        except json.JSONDecodeError:
            not_json.append(str(t))
claim(not not_json, "zustral-stderr.txt は、どれも JSON として読める", ", ".join(not_json))

combined = [str(t) for t in tests if "zustral-stderr.txt" in names_in[t] and names_in[t] & {"program-stdout.txt", "program-stderr.txt"}]
claim(not combined, "zustral-stderr.txt を、program-stdout.txt か program-stderr.txt と一緒に持つテストはない", ", ".join(combined))

stderr_alone = [t for t in tests if "program-stderr.txt" in names_in[t] and "program-stdout.txt" not in names_in[t]]
stderr_and_stdout = [t for t in tests if {"program-stderr.txt", "program-stdout.txt"} <= names_in[t]]
claim(bool(stderr_alone) and bool(stderr_and_stdout), "program-stderr.txt は、単独のテストと、program-stdout.txt と一緒のテストの両方がある", f"単独 {len(stderr_alone)} 個、一緒 {len(stderr_and_stdout)} 個")

no_expected_file = [t for t in tests if not names_in[t] & set(EXPECTED_FILES)]
claim(bool(no_expected_file), "期待ファイルを1つも持たないテストがある", f"{len(no_expected_file)} 個")

without_readme = [t for t in tests if "README.md" not in names_in[t]]
claim(bool(without_readme), "README.md を持たないテストがある", f"{len(without_readme)} 個。例 {without_readme[0] if without_readme else ''}")

suites = sorted(p for p in SUITES.iterdir() if p.is_dir())
claim(all(s.name[:3].isdigit() for s in suites), "スイートのディレクトリは、どれも番号で始まる")
unnumbered = [t for t in tests if not t.name[:1].isdigit()]
claim(bool(unnumbered), "番号で始まらないテストのディレクトリがある", f"{len(unnumbered)} 個。スイート {', '.join(sorted({t.parent.name for t in unnumbered}))}")

suite_readmes = [s for s in suites if (s / "README.md").exists()]
claim(0 < len(suite_readmes) < len(suites), "スイートの直下の README.md は、あるスイートとないスイートがある", f"スイート {len(suites)} 個のうち {len(suite_readmes)} 個")

japanese = re.compile(r"[぀-ヿ一-鿿]")
readmes = [*(t / "README.md" for t in tests if "README.md" in names_in[t]), *(s / "README.md" for s in suite_readmes)]
in_japanese = [str(r) for r in readmes if japanese.search(r.read_text())]
claim(len(in_japanese) <= 1, "スイートとテストの README.md で、ひらがな、カタカナ、漢字を含むものは、多くて1つである", f"{len(readmes)} 個のうち {len(in_japanese)} 個 {', '.join(in_japanese)}")

template = sorted(f.name for f in TEMPLATE.iterdir())
claim(template == ["README.md", "Test.zum"], "test-template/ は README.md と Test.zum だけを持つ", ", ".join(template))

mentions = subprocess.run(
    ["git", "grep", "-l", "test-programs/README", "--", ":!docs/", ":!README.md"],
    capture_output=True,
    text=True,
).stdout.split()
claim(not mentions, "docs/ と README.md のほかに、test-programs/README を名指すファイルはない", ", ".join(mentions))

sys.exit(1 if failed else 0)
