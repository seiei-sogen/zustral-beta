# テストプログラム

コンパイラの end-to-end テストである。リポジトリの根で `python3 test-programs/runner.py` を実行すると、`suites/` のテストをすべて実行する。

runner は、生成した C を、環境変数 `CC` の C コンパイラでコンパイルする。`CC` がなければ `gcc` を使う。clang 16 で実行するコマンドは、`run-the-end-to-end-suite-with-the-clang-16-of-nix.sh` の冒頭にある。

ディレクトリの形は、次のとおりである。

```
test-programs/
    runner.py          # suites/ のテストを実行する
    run-the-end-to-end-suite-with-the-clang-16-of-nix.sh  # suites/ のテストを、clang 16 で実行する
    suites/
        XXX-suite/     # スイート。コンパイラの機能ごとの、テストの集まり
            README.md  # スイートの説明。runner は読まない。ないスイートもある
            YYY-test/  # テスト。置くファイルは、下の表にある
    test-template/     # テストのひな形
    cli-runner.py      # cli/ のテストを実行する。テストの書き方は、このスクリプトの冒頭にある
    cli/               # コマンドラインのテスト
```

スイートのディレクトリには、番号を付ける。テストのディレクトリにも、ふつうは番号を付ける。runner は、名前の順に結果を出す。

## テストのディレクトリに置くファイル

| ファイル | 意味 |
|---|---|
| `Test.zum` | テストのプログラム。`cli.txt` がなければ、runner はこのファイルだけを、本体だけのモジュールとしてコンパイルする |
| `program-stdout.txt` | 期待ファイル。コンパイルが通り、実行して、この出力になる |
| `zustral-stderr.txt` | 期待ファイル。コンパイルが、このエラーで失敗する。中身は `--error-format=json` の JSON である。`program-stdout.txt` とも `program-stderr.txt` とも一緒に置かない |
| `program-stderr.txt` | 期待ファイル。実行が 0 以外で終わり、stderr がこの内容になる。`program-stdout.txt` も置けば、止まる前の stdout も比べる |
| `cli.txt` | コンパイルのコマンド。既定のコマンドを差し替える。書き方は下にある |
| `README.md` | テストの説明。runner は読まない |

表の期待ファイルがどれもなければ、コンパイルが通り、実行して、何も出力せずに正常に終わるはずのテストである。空の期待ファイルは置けない。runner がエラーで止まる。

`Test.zui` を置いても、`cli.txt` がなければ runner は読まない。インターフェースや、ほかのモジュールを使うテストは、`cli.txt` でコンパイルするファイルを名指す。

## `cli.txt` の書き方

`cli.txt` がなければ、runner は次のコマンドでコンパイルする。

```
./zustral compile $DIR/Test.zum --entrypoint=Test:main --target-type=c --output=$C_PATH --error-format=json
```

`cli.txt` には、この形のコマンドを1行で書く。例えば、インターフェースのあるテストは次のとおりである。

```
./zustral compile $DIR/Test.zui,$DIR/Test.zum --entrypoint=Test:main --target-type=c --output=$C_PATH --error-format=json
```

- 語は、空白1つで区切る。引用符は効かない。パスに空白を入れられない。
- 最初の語は `./zustral` にする。runner は、環境変数 `ZUSTRAL` があれば、その値に替える。
- `$DIR` は、テストのディレクトリに置き換わる。インターフェースと本体の組は、`$DIR/Test.zui,$DIR/Test.zum` のようにカンマでつなぐ。
- `$C_PATH` は、runner が C を書き出すパスに置き換わる。`--output=$C_PATH` と書く。
- `--error-format=json` を付ける。コンパイルのエラーの期待ファイルは、JSON で書くからである。
- テストのディレクトリの外のファイル（標準ライブラリなど）も、`$DIR/../../../../standard/src/Equality.zum` のように `$DIR` から指す。リポジトリの根からの相対パスは使わない。`tools/refactoring/equivalence.py` は、`$DIR` を絶対パスに置き換え、同じコマンドを別のディレクトリで実行するからである。根からの相対パスは、runner では通っても、そこで読めない。
