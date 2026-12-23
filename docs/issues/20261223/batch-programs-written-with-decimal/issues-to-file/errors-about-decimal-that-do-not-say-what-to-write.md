# Decimal のエラーの文面が、次に何を書けばよいかを言わない形がある

## いま困っていること

次の形のエラーを読んでも、何を書けばよいかが分からない。どれも、エラーになること自体は仕様のとおりで、間違った値にはならない。
業務バッチを、仕様だけを見て5本書いたときに、最初に当たったのがこの形である。表の1行目は、請求書の「単価 × 数量」を書くと、必ず当たる。

`p` は `Decimal[9, 2]`、`w` は `Decimal[11, 2]`、`q` は `Int32` の変数である。

| 書いた形 | いまの文面（要点） | 足したいこと |
|---|---|---|
| `let a: Decimal[13, 2] := p * q;` | `(widen(x) : Decimal[10, 0])` に変換せよ | その形に直すと、次は「Cannot cast to `Decimal[13, 2]` from `Decimal[19, 2]`」で止まる。積の全体を `exact` か `round` で囲むこと |
| `let a: Decimal[11, 2] := p;` | Cannot cast to `Decimal[11, 2]` from `Decimal[9, 2]` | `widen`（狭くなるなら `exact` か `round`） |
| `let a: Decimal[11, 2] := p + w;` | Both operands to an arithmetic expression must be compatible types | 狭いほうを `widen` で囲むこと |
| `p < w` | Expected a value of type `Decimal[9, 2]`, but got a value of type `Decimal[11, 2]` | 同じ |
| `let a: Decimal[9, 2] := parse("1.5");` | `(parse(text) : Option[Decimal[9, 2]])` と書け | その形に直しても、`Option` から Decimal への変換で止まる。`case` で開くこと |
| `insertBack(&!b, 33.33)`（`b` は `Buffer[Decimal[5, 2]]`） | The type parameter `T` cannot be bound to both `Decimal[5, 2]` and `Float64` | `(33.33 : Decimal[5, 2])` と書くこと |
| `round(p, NearestEven)` | I can't find a variable named `NearestEven` | `NearestEven()` と書くこと |

`p + p - p`、`y mod 4`、`1,234.50` は、`Error during parse.` だけで、括弧、`rem(y, 4)`、桁区切りなしの数を書くことが分からない。これは Decimal に限らない。

## 変えること

上の表の7つの文面に、右の列の内容を足す。触るのは、文面を書いている `lib/*Errors.ml` と、それを出している型検査の所と、テストである。言語の規則は変えない。

## 所有者の判断が要ること

README は、エラーメッセージの改善を、ベータ版ではやらないことに挙げている。だから、直していない。

- A: ベータ版の間は直さない。本実装のエラーの設計に、この表を渡す。
- B: 上の表の7つだけ、文面を足す。

推すのは B である。言語が何のためにあるかに関わる形で、変更は文面だけで済む。

## 経緯

2026-12-23 に、Decimal を使うバッチのプログラムを書いて動かしたときに見つけた。
