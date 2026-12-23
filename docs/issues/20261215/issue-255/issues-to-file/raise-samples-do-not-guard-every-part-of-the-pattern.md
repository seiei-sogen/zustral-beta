`tools/refactoring/samples/raise.tsv` に、`raise_error`、3つのヘルパー、名前の前の区切りを確かめる見本がない

> 直した（2026-12-23）。issue #263 になり、見本を足した。

## いま困っていること

`tools/refactoring/measure.sh` の `RAISE_PATTERN` は、`raise_error`、`ok_or_raise`、`internal_err`、`failwith`、`assert false`、分類ごとのヘルパーの名前、`raise` を数える。ヘルパーの名前と `raise` の前は `(^|[^_a-zA-Z])` で、後は空白、開き括弧、行の終わりで区切る。

`samples/raise.tsv`（#255 で足した）の見本は、`RAISE_PATTERN` の次の部分を確かめていない。どれも、`RAISE_PATTERN` から消しても `measure.sh --self-test` が通る（#255 で確かめた）。

- `raise_error`。ただ1つの `raise_error` の見本の行（`let parse_error ... = raise_error place (Parse e)`）は、`parse_error` でも数えられる。
- ヘルパーのうち `declaration`、`entrypoint`、`generic`。名前を含む見本の行がない。
- 名前の前の区切り `(^|[^_a-zA-Z])`。名前の一部に `raise` やヘルパーの名前を含む呼び出し（`austral_raise`、`my_type_error`）を数えないための区切りである。

いまは、`raise_error` と3つのヘルパーを消すと、記録との比較（`measure.sh` の `MISMATCH metrics.tsv`）が止める。`lib/` と `cli/` に、それを使う行があるからである。ただし、正規表現を変えて記録も取り直す変更では、止めるのは見本だけである。#255 が直した、一覧からヘルパーが漏れる形の壊れ方を、見本は8つのヘルパーのうち5つでしか止めない。名前の前の区切りを消しても、いまの `lib/` と `cli/` には数が変わる行がないので、記録との比較も何も言わない。

## 変えること

`tools/refactoring/samples/raise.tsv` に、次の見本を足す。`measure.sh` は変えない。記録の数は変わらない。

`count` の行。どれも、いまの木にある行である（`lib/Error.ml`、`lib/TypeParser.ml`、`lib/Entrypoint.ml`）。それぞれ、`RAISE_PATTERN` から受け持つ部分を1つ消すと、その行だけが数えられなくなる（#255 で、`grep -cE` で確かめた）。

```
  | Error error -> raise_error place error
     declaration_error place (RegionUsedAsType (original_name name))
                    entrypoint_error place (WrongReturnType rt))
       generic_error place (TypeWrongArity {
```

`skip` の行。いまの正規表現では数えず、`(^|[^_a-zA-Z])` を消した正規表現では数える（#255 で、`grep -cE` で確かめた）。

```
  austral_raise (Austral_error e)
    my_type_error place e
```

## 経緯

- 名前の前の区切りは、#255 のセルフレビューの2回目で、`raise_error` と3つのヘルパーは、#255 の実装の敵対的な検証で見つけた。#255 の計画は、見本を計画の案のパッチと同じ行に決め、表の検査のスクリプトがそれを比べるので、#255 では足さなかった。
- `raise_error`、ヘルパーの一覧、名前の前の区切りは、計測を入れた PR #136 からある。
