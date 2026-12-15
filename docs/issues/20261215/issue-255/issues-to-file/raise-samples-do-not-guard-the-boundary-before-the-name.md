`tools/refactoring/samples/raise.tsv` に、名前の前の区切りを確かめる見本がない

## いま困っていること

`tools/refactoring/measure.sh` の `RAISE_PATTERN` は、分類ごとのヘルパーの名前と `raise` の前を、`(^|[^_a-zA-Z])` で区切る。`austral_raise` や `my_type_error` のような、名前の一部に `raise` やヘルパーの名前を含む呼び出しを、数えないためである。

`samples/raise.tsv`（#255 で足した）の見本は、名前の後の区切り（空白、開き括弧、行の終わり）を確かめるが、名前の前の区切りを確かめる行がない。`RAISE_PATTERN` から `(^|[^_a-zA-Z])` を消しても、`measure.sh --self-test` は通る。いまの `lib/` と `cli/` には、前の区切りで数えなくなる行がないので、記録との比較も何も言わない。

次の2行は、いまの正規表現では数えず、`(^|[^_a-zA-Z])` を消した正規表現では数える（#255 のセルフレビューで、`grep -cE` で確かめた）。

```
  austral_raise (Austral_error e)
    my_type_error place e
```

## 変えること

`tools/refactoring/samples/raise.tsv` に、`skip` の見本を2行足す。上の2行である。`measure.sh` は変えない。記録の数は変わらない。

## 経緯

- #255 のセルフレビューの2回目で見つけた。#255 の範囲（名前の後の区切りと、ヘルパーの一覧）の外で、#255 の計画は見本を計画の案のパッチと同じ行に決めているので、#255 では足さなかった。
- 前の区切りは、計測を入れた PR #136 からある。
