# インターフェースに宣言したインスタンスを、モジュールの本体で2回定義しても、エラーにならない

> 直した（2026-12-23）。詳しくは「経緯」にある。

## 起きること

インターフェースに `instance Name(Bool);` があると、本体に `instance Name(Bool) is … end;` を2つ書いても、コンパイルが通る。呼び出しは、1つ目の定義を使う。
インターフェースのないモジュールでは、同じ本体が `Instance overlaps.` で断られる。

組み込みの `lib/builtin/Pervasive.zum` に、実例がある。`instance Remainder(Nat8)` が2つあり（1998 行と 2034 行）、2つ目のメソッドは引数も戻り値も `Int8` である。型クラスの引数の型（`Nat8`）と違うが、これも通っている。

## 再現

`07d6b1d9` のコンパイラで確かめた。`1` が出る。

```
module Dup is
    typeclass Name(T: Free) is
        method name(x: T): Int32;
    end;
    instance Name(Bool);
    function main(): ExitCode;
end module.
```

```
module body Dup is
    instance Name(Bool) is
        method name(x: Bool): Int32 is
            return 1;
        end;
    end;
    instance Name(Bool) is
        method name(x: Bool): Int32 is
            return 2;
        end;
    end;
    function main(): ExitCode is
        printLn(name(true));
        return ExitSuccess();
    end;
end module body.
```

```
zustral compile Dup.zui,Dup.zum --entrypoint=Dup:main --output=dup && ./dup
```

## 期待する動き

2つ目の定義の位置で、`Instance overlaps.` を出す。`Pervasive.zum` の2つ目の `Remainder(Nat8)` は消す。

## 経緯

issue #58 で、プログラムが止まる所を洗い出したときに見つけた。原因の箇所は調べていない。
直した。原因は `lib/CombiningPass.ml` の `parse_def` で、インターフェースにあるインスタンスの定義を、2つ目も「もう処理した」として捨てていた。2つ目の定義の位置で `Instance overlaps.` を出し、`Pervasive.zum` の2つ目の `Remainder(Nat8)` を消した。消した定義は、見出しのほかは、残る `Remainder(Int8)` と同じだった。
