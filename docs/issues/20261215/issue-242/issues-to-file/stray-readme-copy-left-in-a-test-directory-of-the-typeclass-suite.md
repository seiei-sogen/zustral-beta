`test-programs/suites/008-typeclasses/015-foreign-tc-local-type/` に、上流から残った `README copy.md` がある

> 直した（2026-12-23）。issue #262 になり、ファイルを消した。

## いま困っていること

`test-programs/suites/008-typeclasses/015-foreign-tc-local-type/README copy.md` は、ほかのテストの説明の写しである。中身は `Test that an orphan instance fails.` で、このテストの `README.md`（`Test of the orphan rules with a foreign typeclass and a local type.`）と違う。`runner.py` も、`tools/refactoring/` の道具も、このファイルを読まない。

スイートのテストのディレクトリで、ソース（`.zum`、`.zui`）、`runner.py` が読む4つの名前（`zustral-stderr.txt`、`program-stdout.txt`、`program-stderr.txt`、`cli.txt`）、`README.md` のどれでもないファイルは、これだけである。#242 の観察（`docs/issues/20261215/issue-242/observations/survey-the-files-in-the-test-directories-of-the-suites.py`）で確かめた。#242 は、`test-programs/README.md` に、テストのディレクトリに置くファイルの表を書く。このファイルは、その表にない。

## 変えること

`README copy.md` を消す。テストの振る舞いは変わらない。runner も `equivalence.py` も読まないファイルだからである。

## 経緯

上流の Austral のコミット `b01073aa`（2022-07-09、Rename directories）から残っている。#242 の事前調査で見つけ、#242 の計画で範囲外にした。
