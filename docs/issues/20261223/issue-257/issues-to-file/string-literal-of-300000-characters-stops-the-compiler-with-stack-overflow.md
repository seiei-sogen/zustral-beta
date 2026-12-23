# 30 万字の文字列リテラルで、コンパイラが `Stack overflow` で止まる。10 万字では、コンパイルに 8 秒かかる

## 起きること

文字列リテラルが 300,000 字あると、コンパイラが `Internal compiler error: Stack overflow` で止まる（既定の 8 MB のスタック、終了コード 255）。プログラムに誤りはない。
それより短くても、コンパイルの時間が、長さの2乗で伸びる。CPU の時間は、25,000 字で 0.5 秒、50,000 字で 2.4 秒、100,000 字で 8.6 秒だった。200,000 字は、60 秒で終わらなかった。

## 再現

`43b91cae` のコンパイラで確かめた。#257 を直した後も、512 KB のスタックで、40,000 字のリテラルが、前と同じく止まる。

```
python3 -c "
print('module body Test is\n    function main(): ExitCode is\n        let s: Span[Nat8, Static] := \"' + 'a' * 300000 + '\";\n        return ExitSuccess();\n    end;\nend module body.')" > Test.zum
zustral compile Test.zum --entrypoint=Test:main --target-type=c --output=Test.c
```

原因は2つある。どちらも、文字列を文字のリストにして扱う所である。

- `lib/Escape.ml` の `escape_list` が、1文字ごとに1段深くなる。gdb で、溢れた所がここであることを見た。
- `lib/Util.ml` の `string_implode` が、`List.nth` で1文字ずつ取り出す。長さの2乗の手間がかかる（コードを読んだ。時間の内訳は、測っていない）。

## 期待する動き

リテラルの長さに比例する時間で、C になる。スタックは、長さと関係なく足りる。

## 経緯

issue #257（文の数と宣言の数だけ深くなる再帰）を直したときに、範囲の外で見つけた。直していない。
