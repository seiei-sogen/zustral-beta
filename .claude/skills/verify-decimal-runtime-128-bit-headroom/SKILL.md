---
name: verify-decimal-runtime-128-bit-headroom
description: Decimal の実行時の算術（lib/decimal-runtime/）が、どの入力でも 128 ビットの途中結果をあふれさせず、C の未定義動作を起こさず、結果の精度に収まる係数だけを返すことを、CBMC で検証する。lib/decimal-runtime/ のファイルを変えたり足したりしたとき、除算・丸め・加減算・変換の実装に手を入れたときに使う。
---

# Decimal の実行時の 128 ビットの余裕を検証する

## 何を保証するか

- **性質。** コンパイラが渡しうるどの入力でも、Decimal の実行時の関数は、128 ビット（と 64 ビット）の途中結果を折り返さず、C の未定義動作（符号付きのあふれ、幅を超えるシフト、配列の外の読み書き）を起こさない。成功したときの係数は、結果の型の精度に収まる。
- **壊れたときの害。** 途中の値が黙って折り返すと、桁あふれのエラーにならずに、間違った金額が計算され、そのまま出力される。

ふつうのテスト（`test-decimal-runtime/compare-with-exact-arithmetic/` の突き合わせ）は、生成した入力の範囲でしか確かめない。符号なしの折り返しは、UBSan も検出しない。この検証は、決めた入力の範囲の全体を確かめる。

## 実行する

リポジトリのルートで、1コマンドで実行する。CBMC は `shell.nix` が nixpkgs 23.05 から入れる（CBMC 5.76.1）。

```bash
nix-shell --command 'tools/formal-verification/decimal-runtime-128-bit-headroom/check-decimal-runtime-headroom.sh'
```

クラウド環境では、先に `tools/coding-agent-setup/fetch-pinned-nixpkgs-with-git.sh` を1回実行する（AGENTS.md）。

- 期待する出力は、ハーネスごとの `verified <ハーネス> <秒>` と、最後の `all checks as expected` である。終了コードは 0 である。
- ハーネスは、コアの数だけ並べて実行する。下の表の CPU 時間の合計が、約 12 分である。どれも 2026-12-23 に、ほかの作業で混んだ 4 コアの機械で測ったので、経過時間は書かない。
- `--mutants` を付けると、実行時をわざと壊した 20 個の変種でも実行し、どれも検出されることを確かめる。検証やハーネスを変えたときは、必ず付けて実行する。変種も含めた CPU 時間の合計は、約 18 分である。
- `--keep` を付けると、CBMC のログを消さずに、その場所を表示する。
- `--runtime <ディレクトリ>` で、`lib/decimal-runtime/` と同じ形の、別のディレクトリを検証する。

## 対象と記録

**同期したコミット：`6d4eb852b2cd4aa424f746bb9fb0b39d1a535948`。**
このコミットで、下の表の関数を読み、検証がそのとおりに書かれていることを確かめた。`multiply-and-round.c` と、その2つの変種は、後から足した（2026-12-23、issue #63）。

| ハーネス（`harnesses/`） | 検証する関数（`lib/decimal-runtime/`） | 確かめること | CPU 時間 |
|---|---|---|---|
| `add.c` | `au_decimal_add`、`au_decimal_store_within_precision`、`au_decimal_magnitude_of`、`au_decimal_power_of_ten` | あふれと未定義動作がない。和が精度に収まらないときに限って桁あふれになり、成功すれば正確な和を返す | 1 秒 |
| `subtract.c` | `au_decimal_subtract` | 同上（差） | 3 秒 |
| `multiply.c` | `au_decimal_multiply` | P1 + P2 ≤ 38 のとき、積があふれない | 15 秒 |
| `divide.c` | `au_decimal_divide`、`au_decimal_compare_dropped_part_with_half`、`au_decimal_store_rounded`、`au_decimal_rounds_away_from_zero` | すべての桁数（割る数のスケール + 結果のスケール − 割られる数のスケール。−38 から 76）で、あふれと未定義動作がない。割る数が 0 のときに限ってゼロ除算になる。成功した結果は精度に収まる | 76 秒 |
| `multiply-and-round.c` | `au_decimal_multiply_and_round` | どの係数とスケールでも、76 桁までの積を2つに分けて持つ途中の値が、あふれない。成功した結果は精度に収まる | 30 秒 |
| `round.c` | `au_decimal_round`（スケールを下げる場合） | あふれと未定義動作がない。成功した結果は精度に収まる | 4 秒 |
| `exact.c` | `au_decimal_exact`（スケールを下げる場合） | 同上 | 4 秒 |
| `raise-scale.c` | `au_decimal_raise_scale` | 同上 | 410 秒 |
| `widen.c` | `au_decimal_widen` | 新しいスケールが元のスケール以上で、結果が 38 桁に収まるとき、あふれない | 58 秒 |
| `round-to-integer.c` | `au_decimal_round_to_integer`、`au_decimal_store_within_integer_range` | あふれと未定義動作がない。成功した結果は、整数型の最小値から最大値までに入る | 4 秒 |
| `exact-to-integer.c` | `au_decimal_exact_to_integer` | 同上 | 11 秒 |
| `round-from-float64.c` | `au_decimal_round_from_float64` | NaN と無限大を含むすべての Float64 で、あふれ、幅を超えるシフトがない。成功した結果は精度に収まる | 2 秒 |
| `approximate.c` | `au_decimal_approximate` | あふれと未定義動作がない。0 は正のゼロになる。ほかは、符号を保ち、指数が 2 の −127 乗から 127 乗までの正規化数になる | 57 秒 |
| `parse.c` | `au_decimal_parse` | 40 バイトまでのすべての列で、あふれと未定義動作がなく、列の外を読まない。`au_decimal_raise_scale` に渡す係数とスケールは、`raise-scale.c` が確かめた範囲に入る | 19 秒 |
| `write-canonical-text.c` | `au_decimal_write_canonical_text` | 38 桁までのすべての係数とスケールで、あふれと未定義動作がない。書くのは 1 から 41 バイトで、渡された領域の外に書かない | 21 秒 |

`au_decimal_round` と `au_decimal_exact` は、スケールを上げる場合（新しいスケールが元のスケール以上）に、`au_decimal_raise_scale` の結果をそのまま返す。だから、その場合は `raise-scale.c` が確かめる。`round.h` か `exact.h` のその行を変えたら、`round.c` か `exact.c` の `__CPROVER_assume(new_scale < scale)` を見直す。

`au_decimal_round_from_float64` も、値が整数の場合に `au_decimal_raise_scale` を呼ぶ。`round-from-float64.c` は、その関数を、`raise-scale.c` が確かめた範囲の任意の結果に置き換えて見る。`raise-scale.c` の前提（係数は 10^38 未満）を超える整数は、`au_decimal_raise_scale` の最初の検査が桁あふれにする。これは読んで確かめた。

失敗したときに止まる入口（`arithmetic/add-or-stop.h` など、名前が `-or-stop.h` で終わるファイル）と、`outcome/` のメッセージを出す関数には、ハーネスがない。入口は、上の表の関数を呼び、失敗ならメッセージを出して止まるだけで、係数を計算しない。

2026-12-23 に、検証の向け先を、試作（`docs/research/decimal-prototype/runtime/`）から本番の実行時に変えた。試作のリテラルの係数を検証していたハーネスは、外した。本番では、リテラルの係数を、コンパイラ（`lib/DecimalConstantOfLiteral.ml`）が計算するからである。

### 変更が検証に触れるかの見分け方

次のどれかを変えたら、触れている。検証を実行する。

- `lib/decimal-runtime/` の中のファイル。
- コンパイラが実行時に渡す値の範囲。精度は 1 以上 38 以下、スケールは 0 以上で精度以下、`au_decimal_multiply` では P1 + P2 ≤ 38、`au_decimal_widen` では新しいスケールが元のスケール以上で結果が収まる。どれもハーネスの `__CPROVER_assume` に書いてある。
- `tools/formal-verification/decimal-runtime-128-bit-headroom/` の中のファイル。

同期したコミットから後に、対象のファイルが変わったかは、次で分かる。

```bash
git log --oneline 6d4eb852b2cd4aa424f746bb9fb0b39d1a535948..HEAD -- lib/decimal-runtime tools/formal-verification/decimal-runtime-128-bit-headroom
```

### 同期したコミットを進める

上の表の関数を読み直し、ハーネスの前提と、2つの `inject-*.py` の不変条件が、新しいコミットのコードを正しく書いていると確かめてから、`--mutants` を付けて実行する。すべて期待どおりなら、上の「同期したコミット」を新しいコミットに書き換える。検証を実行しただけで、読み直していないなら、進めない。

## 失敗を読む

失敗したハーネスの下に、CBMC が破られたと報告した性質が、実行時のファイルの行番号つきで出る。`arithmetic/divide.h` の行番号は、不変条件を入れた写しのものである。筆算のループの見出しより後は 2 行、内側のループの見出しより後は 4 行、`divide.h` より大きい。`conversion-with-float64/` の2つのファイルも、ループの見出しごとに 2 行ずつ増える。写しは、`--keep` で残したディレクトリの `include/decimal-runtime/` にある。性質の名前がなく、ログの末尾だけが出たときは、CBMC かその前の段が止まっている。下の見分け方の最後の3つを見る。`--keep` を付けて再実行し、ログ（`<ハーネス>.log`）を読む。反例のトレースが要るなら、ログにある `cbmc` のコマンドに `--trace` を足して実行する。トレースの入力（`dividend`、`divisor`、`scale` など）を、どの演算が、どの値で折り返すかの手順に直して報告する。

本物のバグか、検証の誤りかは、次で見分ける。

- **`overflow`、`undefined-shift`、`array_bounds` の失敗、または `fits the result precision`、`exact sum` などのハーネスの表明の失敗。** トレースの入力が、コンパイラが実際に渡しうる値なら、本物のバグである。渡しえない値なら、ハーネスの前提が広すぎる。前提を狭めるのは、コンパイラがその範囲を保証している根拠（`docs/decimal.md` の節、型検査のコード）を示せるときだけである。
- **`loop invariant is preserved` または `established` の失敗。** `au_decimal_divide` の筆算の不変条件（`inject-long-division-loop-invariant.py`）が、コードと合っていない。ループの中身を変えたなら、不変条件を書き直す。変えていないなら、コードが不変条件の保っていた事実（余りは割る数より小さい、商は 10^38 未満、1桁は 9 以下）を壊している。これは本物のバグである。`Float64` との変換のループの不変条件は、`inject-float64-conversion-loop-invariants.py` にある。見分け方は同じである。
- **`the loop is not found exactly once`。** `Float64` との変換のループの見出しの行が変わった。`inject-float64-conversion-loop-invariants.py` の見出しと不変条件を書き直す。
- **`the long-division digit loop is not found exactly once`。** `au_decimal_divide` の筆算のループの見出しの行が変わった。新しいループに合わせて、`inject-long-division-loop-invariant.py` の見出しと不変条件を書き直す。
- **`unwinding assertion` の失敗。** ループの回数の上限（`au_decimal_power_of_ten` は 40、それ以外は 41）が足りない。コードのループが長くなったなら、スクリプトの `--unwind` と `--unwindset` を上げる。
- **`Inner loop ... does not have contracts`。** 筆算のループの中に、新しいループか、ループのある関数の呼び出しが入った。その関数を `--unwindset` で先に展開するか、そのループにも不変条件を書く。

性質が破られたときに、性質やハーネスの前提を弱めて通してはいけない。反例をそのまま報告する。実行時のコードを直すのは、ユーザーが頼んだときだけである。

## 意図した変更に検証を合わせる

- **関数を足したとき。** `harnesses/` に、その関数のハーネスを1ファイル足す。共通の部分は `decimal-runtime-under-check.h` にある。スクリプトは、`harnesses/` にあるハーネスをすべて実行する。その関数を壊す変種を1つ以上、`mutants/<ハーネスの名前>.sh` に `mutant` の行で書き、`--mutants` で検出されることを確かめる。上の表に行を足す。
- **入力の範囲が変わったとき。** ハーネスの `__CPROVER_assume` を、`docs/decimal.md` の新しい範囲に合わせる。
- **`au_decimal_divide` の筆算を書き換えたとき。** 不変条件を書き直す。書き直したら、`--mutants` を付けて実行し、`divide-multiplies-remainder-by-ten` と `divide-appends-digits-past-the-limit` が検出されることを確かめる。

## 範囲と前提

- **検証する範囲。** 上の表の関数ごとに、精度とスケールのすべての組と、それに収まるすべての係数（`au_decimal_round_from_float64` は、Float64 のすべてのビットの並び）。`au_decimal_parse` は、40 バイトまでの列で確かめる。2 の 128 乗は 39 桁なので、128 ビットで折り返しうる長さは、この中に入る。ほかは、範囲を小さく切ってはいない。`au_decimal_divide` は、P1 = P2 = 38 の係数とすべてのスケールを入れる。どの精度の係数も 10^38 未満なので、すべての精度を含む。
- **筆算のループと、`Float64` との変換のループ。** 回数で展開せず、不変条件で検証する。CBMC は、ループに入るときに不変条件が成り立つことと、任意の1回の繰り返しが不変条件を保つことを確かめる。だから回数によらない。不変条件は注釈で、コードの計算を変えない。
- **検証しないこと。**
  - **計算した値が正しいこと**（丸めモードどおりに丸めた商になっているか、最も近い `Float64` になっているか）。これは `test-decimal-runtime/compare-with-exact-arithmetic/` の突き合わせが、Python の分数の計算と比べて確かめる。CBMC で値まで確かめると、128 ビットの除算や乗算の等しさを示すことになり、試作の `zd_round` も `au_dec_lit` も 10 分を超えて終わらなかった（2026-11-24 に試した）。
  - 失敗すべきときに失敗すること。ただし `au_decimal_add` と `au_decimal_subtract` と、`au_decimal_divide` の割る数が 0 の場合は確かめる。
  - 符号付きと符号なしの間の変換。`au_decimal_magnitude_of` は、わざと負の値を符号なしへ変換するので、CBMC の `--conversion-check` は使わない。結果が精度に収まることの表明が、変換で値が変わった場合を捕まえる。
  - 符号なしの値の左シフトで、上の桁が落ちること。CBMC の `--unsigned-overflow-check` は、符号なしの `<<` を見ない（CBMC 5.76.1 で確かめた）。読んで確かめたことは、次のとおりである。変えたら、読み直す。
    - `au_decimal_round_from_float64` の `high << 64` は、上の桁が落ちる場合（`high >> 64 != 0`）を、次の行が桁あふれにする。`(unsigned long long)high << 63` は、`high` のいちばん下の1ビットを `low` の上へ移すもので、残りはわざと捨てる。`(au_decimal_t)significand << exponent` は符号付きなので、CBMC が見る。
    - `au_decimal_approximate` の `<< 52` は、指数が範囲に入ることの表明が見る。`<< 63` は、0 か 1 をずらす。
  - C コンパイラが CBMC と同じ意味で `__int128` と `__builtin_*_overflow` を訳すこと。CBMC は、64 ビットの gcc と clang の意味で解釈する。対応する C コンパイラとターゲットは、`docs/decimal.md` の2節にある（issue #68）。
- **前提。** コンパイラが、上の範囲の外の値を実行時に渡さないこと。

## 検証が失敗しうることの確認

`--mutants` は、`lib/decimal-runtime/` の断片を1つずつ置き換えた 20 個の変種を作り、それぞれ決めたハーネスが失敗することを確かめる。どれかが検出されなければ、終了コードは 0 にならない。たとえば、`divide-multiplies-remainder-by-ten` は余りを 10 倍して 128 ビットを折り返させ、`divide-appends-digits-past-the-limit` は商の早めの打ち切りを消す。
