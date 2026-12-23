# `modularDivide` に、`Int32` か `Int64` の最小値と -1 を渡すと、プログラムが SIGFPE で落ちる

> 直した（2026-12-23）。詳しくは「経緯」にある。

## 起きること

`modularDivide(minimum_int32, -1)` で、プログラムが SIGFPE で落ちる（終了コード 136）。メッセージは出ない。`Int64` も同じである。
`Int8` と `Int16` では落ちず、最小値（-128 と -32768）を返す。

## 再現

`07d6b1d9` のコンパイラで確かめた。

```
module body Test is
    function main(): ExitCode is
        let least: Int32 := minimum_int32;
        let minus_one: Int32 := -1;
        printLn(modularDivide(least, minus_one));
        return ExitSuccess();
    end;
end module body.
```

```
zustral compile Test.zum --entrypoint=Test:main --output=test
./test; echo $?
```

原因は、`lib/builtin/Pervasive.zum` の `modularDivide` が、C の `$1 / $2` をそのまま使うことである。C では、この除算は未定義の動作である。x86-64 の除算の命令は、商が 32 ビットに収まらないと例外を出す。`Int8` と `Int16` は、C が `int` に広げてから割るので、収まる。

## 期待する動き

`modularAdd` などと同じく、あふれた分を捨てる。どの型でも、最小値を返す。`trappingDivide` と `rem` は、同じ引数で `Overflow in …` を出して止まる。

## 経緯

issue #58 で、プログラムが止まる所を洗い出したときに見つけた。
直した。`Int32` と `Int64` で、最小値を -1 で割るときは、割らずに最小値を返す。4つの型を、スイート `012-numbers` の `modular-divide-least-*-by-minus-one` で固定した。
