# Decimal の実行時の突き合わせ

`lib/decimal-runtime/` の C の結果を、Python の分数の計算と、演算ごとに比べる。続けて、実行時の1か所をわざと誤りに書き換えた変種（mutant）を、比べる相手にして、突き合わせが見つけることを確かめる。

```sh
nix-shell --command 'python3 test-decimal-runtime/compare-with-exact-arithmetic/compare-every-operation-and-its-mutants.py'
```

- 比べる前に、失敗した演算が `docs/decimal.md` の 8.1節のメッセージで止まることを確かめる。件は `failed_operation_stops_the_program.py` にある。どの演算も、同じ `outcome/stop-unless-succeeded.h` で止まる。
- 引数に演算の名前（`add divide` など）を書くと、その演算だけを比べる。
- C コンパイラは、環境変数 `CC` で選ぶ。既定は `cc` である。clang は、`nix-shell --arg withClang16ForChecksThatCompileCWithClang true` の中で `CC=clang` にする。nix の clang でなければ、止まる。
- 成功すると、最後の2行が `match N / mismatch 0` と `mutants detected N / not detected 0` になる。

## 演算を足す

ファイルを足すだけでよい。ほかの演算のファイルも、共通のファイルも、書き換えない。スクリプトは、`operations/` にある組をすべて実行する。

1. **`lib/decimal-runtime/` に、実行時のファイルを足す。** 要るファイルを、自分で `#include "../…"` と取り込む。先頭は `#pragma once` にする。名前は `au_` で始める。libc のヘッダを取り込まず、libc の関数を宣言しない。失敗する演算は `au_decimal_outcome_t` を返し、成功したときだけ、出力の引数に書く。例外は `au_decimal_parse` で、失敗の種類が1つなので、成功なら 1、失敗なら 0 を返す。
2. **`operations/<演算>.c` を足す。** 最初に `operation-test-program.h`、次に実行時のファイルを取り込み、`run_operation` を定義する。`run_operation` は、引数を `next_coefficient()`、`next_int()`、`next_argument()`（空白のない文字列）で読み、結果を1行で書く。失敗する演算の結果は `print_outcome` で、失敗しない演算の係数は `print_coefficient` で書く。ほかの形の結果は、`printf` で書いてよい。
3. **`operations/<演算>.py` を足す。** 次の2つを定義する。名前は、Python のモジュールの名前に使える形（`from_float64` など）にして、`.c` と揃える。
   - `cases(rng, random_cases)`。引数の組と、期待する行を、順に `yield` する。引数の組は、`.c` が読む順である。期待する行は、係数か、失敗の名前（`exact_arithmetic.py` の `OVERFLOW` など）である。乱数は、渡された `rng` だけから取る。端の件は、乱数に任せずに並べる。0、負、真ん中、10 の P 乗の前後、スケール 0 と P、P = 38 である。`coefficients_to_test.py` に、部品がある。
   - `MUTANTS`。その演算の件で見つかるはずの変種を、`Mutant` で並べる。なければ `[]` にする。書き換える断片は、ファイルの中に1回だけ現れるものにする。サニタイザが止めることを期待する変種は、`detected_by_sanitizer=True` にする。

128 ビットの途中結果があふれないことの検証（CBMC）も、ファイルを足す形である。スキル `verify-decimal-runtime-128-bit-headroom` の「意図した変更に検証を合わせる」に、書き方がある。
