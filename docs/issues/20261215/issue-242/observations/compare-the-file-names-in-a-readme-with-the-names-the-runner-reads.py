#!/usr/bin/env python3
"""README が書くファイルの名前と、test-programs/runner.py がテストのディレクトリから読む名前を比べる。

使い方（リポジトリの根で）:
  python3 docs/issues/20261215/issue-242/observations/compare-the-file-names-in-a-readme-with-the-names-the-runner-reads.py [README のパス]

README のパスを省くと、test-programs/README.md を読む。
runner が読む名前は、runner.py の `_get_file_contents(test_dir, "...")` と、既定のコマンドの
`os.path.join(test.directory, "...")` から取る。README の名前は、`.txt`、`.zum`、`.zui` で終わる語から取る。
確かめるのは2つである。runner が読む名前が、どれも README にあること。README の `.txt` の名前が、
どれも runner が読む名前であること。どちらかが崩れれば NG を出し、終了コード 1 で終わる。
"""
import pathlib
import re
import sys

runner = pathlib.Path("test-programs/runner.py").read_text()
read_by_runner = set(re.findall(r'_get_file_contents\(\s*test_dir,\s*"([^"]+)"', runner))
read_by_runner |= set(re.findall(r'os\.path\.join\(test\.directory, "([^"]+)"\)', runner))
if not read_by_runner:
    sys.exit("runner.py から、読む名前を1つも取れなかった")

readme_path = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "test-programs/README.md")
named_in_readme = set(re.findall(r"[\w.-]+\.(?:txt|zum|zui)\b", readme_path.read_text()))

missing = sorted(read_by_runner - named_in_readme)
not_read = sorted(name for name in named_in_readme - read_by_runner if name.endswith(".txt"))
print(f"runner が読む名前: {', '.join(sorted(read_by_runner))}")
print(f"{'ok' if not missing else 'NG'}    runner が読む名前は、どれも {readme_path} にある" + (f"  [ない: {', '.join(missing)}]" if missing else ""))
print(f"{'ok' if not not_read else 'NG'}    {readme_path} の .txt の名前は、どれも runner が読む" + (f"  [読まない: {', '.join(not_read)}]" if not_read else ""))
sys.exit(1 if missing or not_read else 0)
