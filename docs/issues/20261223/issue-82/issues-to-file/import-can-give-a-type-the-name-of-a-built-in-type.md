取り込みで付けた名前が組み込みの型の名前と同じでも、エラーにならず、組み込みの型が隠れる

## 起きること

`import Lib (Money as Int32);` と書けて、そのモジュールの中では、`Int32` が `Money` を指す。組み込みの `Int32` は使えなくなる。エラーは、名前がぶつかっていることを言わない。

`record Int32` という宣言は、#51 でエラーになった。その検査（`lib/Env.ml` の `name_must_be_free`）は、宣言の名前だけを見る。取り込みで付ける名前は見ない。`Decimal` でも同じである。

コミット 07d6b1d と 255e654a で、同じ結果だった。

| 取り込んだモジュールに書いたもの | 結果 |
|---|---|
| `import Lib (Money as Int32);` と `let d: Int32 := 5;` | 「Cannot cast to `Int32` from `Int32`」 |
| `import Lib (Money as Int32);` と `let d: Int32 := Int32(x => 5);` | 通る。`d` は `Money` である |
| `import Lib (Hidden as Int32);` と `sizeof(Int32)`（`Hidden` の欄は `Int64` が1つ） | 通る。4 ではなく 8 になる |
| `import Lib (double as Int32);` と `let d: Int32 := 5;`（`double` は関数） | 「Unable to find a type with the name `double`.」 |
| `import Lib (Money as Decimal);` と `let d: Decimal[7, 2] := 1.5;`（255e654a） | 「Only `Decimal` takes integer literals as type arguments, but I found `7` among the type arguments of `Money`.」 |

## 再現

```
module Lib is
    record Money: Free is
        x: Int32;
    end;
end module.
```

```
module body Lib is
end module body.
```

```
import Lib (Money as Int32);

module body Test is
    function main(): ExitCode is
        let d: Int32 := 5;
        printLn(d);
        return ExitSuccess();
    end;
end module body.
```

`zustral compile Lib.zui,Lib.zum Test.zum --entrypoint=Test:main --target-type=c --output=out.c`

## 期待する動き

取り込みで付けた名前が、組み込みの型の名前と同じなら、取り込みの位置でコンパイルエラーにする。宣言の名前と同じ扱いである。

## 経緯

#82（`Decimal` という名前の予約）の確認で見つけた。#51 と #28 の残りである。
