変数の名前が、生成する C の名前と重なると、エラーなしに間違った値で動く

`docs/issues/20261215/issue-250/issues-to-file/user-variables-named-like-the-c-names-the-code-generator-makes.md` の続きである。そこには、C コンパイラのエラーで止まる形がある。ここには、止まらない形がある。

## 起きること

利用者の変数は、C の予約語を除いて、書いたとおりの名前で C に出る。生成した名前がファイルのスコープにあると、変数がそれを隠す。名前を関数として呼ぶ所や、型として宣言に書く所では、C コンパイラが止まる。値として使う所と `sizeof` では、止まらない。

どれも、07d6b1d のコンパイラと、一時変数を `_tmp<番号>` にした後のコンパイラで、同じ結果だった（gcc 12.2.0）。どれも警告も出ない。番号は、組み込みのモジュールが変わると動く。

| `main` に書く文 | 期待 | 実際 |
|---|---|---|
| `let decl_285: Fn[Int32, Int32] := plus;` の後で `let g: Fn[Int32, Int32] := triple;`、`apply(g, 10)`（`triple` が `decl_285`） | 30 | 11 |
| `let decl_285: Fn[Int32, Int32] := triple;`、`apply(decl_285, 10)` | 30 | 落ちる |
| 総称関数 `ident` が `mono_14` のとき、`mono_14: Fn[Int32, Int32]` に `plus` を入れ、`ident` を値にして 10 で呼ぶ | 10 | 11 |
| `let mono_14: Int8 := 1;` の後で `sizeof(Pair)`（`Int64` の欄が2つの `Pair` が `mono_14`） | 16 | 1 |
| `let au_int32_t: Int64 := 1;` の後で `sizeof(Int32)` | 4 | 8 |
| 引数 `size_t: Int8` の関数で `return sizeof(ByteSize);` | 8 | 1 |
| `let mono_13_tag_Red: Int32 := 1;` の後で `Red()` を作り、別の関数の `case` で見る | Red | Green |
| `let int: Int32 := 5;` の内側のブロックで、`let au_ckw_int: Int32 := 100;` の後に `int` を読む | 5 | 100 |

## 再現

```
module body Test is
    function main(): ExitCode is
        let int: Int32 := 5;
        if true then
            let au_ckw_int: Int32 := 100;
            printLn(int);
        end if;
        return ExitSuccess();
    end;
end module body.
```

`zustral compile Test.zum --entrypoint=Test:main --output=./out && ./out` は、`5` ではなく `100` を出力する。

## 所有者の判断が要ること

直し方は、問いの表の問い 19 で聞いている。案 A（利用者の名前のすべてに接頭辞を付ける）と、案 B（`decl_`、`mono_`、`meth_`、`au_` で始まる名前と `size_t` だけを避ける）は、試作のコンパイラで試した。どちらでも、上の表の 8 つの形が正しい値になった。案 B に `size_t` を入れないと、`size_t` の形が残る。案 C（残りは直さない）では、全部が残る。推奨は案 A である。
