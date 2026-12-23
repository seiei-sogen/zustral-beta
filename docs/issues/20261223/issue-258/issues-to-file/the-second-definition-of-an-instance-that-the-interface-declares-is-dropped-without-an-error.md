インターフェースが宣言したインスタンスを、本体が2回定義すると、2つ目が、検査されずに黙って捨てられる

## 起きること

モジュールのインターフェースがインスタンスを宣言し、本体が同じインスタンスを2回定義しても、コンパイルが通る。プログラムは、1つ目の定義を使う。2つ目は、エラーにならずに捨てられる。2つ目のメソッドの本体は、型検査もされない。

関数、レコード、union、型クラスの同じ形は、#126 で断るようになった。インスタンスは、その検査に入っていない。

インターフェースが宣言しないインスタンスを本体が2回定義すると、`Instance overlaps.` で断られる（`test-programs/suites/008-typeclasses/007-trivial-duplicate`）。

## 再現

`Test.zui`:

```
module Test is
    typeclass Shown(T: Free) is method shown(x: T): Int32; end;
    instance Shown(Int32);
    function main(): ExitCode;
end module.
```

`Test.zum`:

```
module body Test is
    instance Shown(Int32) is method shown(x: Int32): Int32 is return 1; end; end;

    instance Shown(Int32) is method shown(x: Int32): Int32 is return nil; end; end;

    function main(): ExitCode is
        let x: Int32 := 0;
        printLn(shown(x));
        return ExitSuccess();
    end;
end module body.
```

```bash
./zustral compile Test.zui,Test.zum --entrypoint=Test:main --target-type=exe --output=prog && ./prog
```

終了コードは 0 で、`1` を印字する。2つ目の `return nil;` は、`Int32` を返すメソッドの型の誤りだが、報告されない。`07d6b1d9`（master）のコンパイラで実行した。

組み込みのモジュールにも、この形が1つある。`lib/builtin/Pervasive.zum` の 2034 行目の `instance Remainder(Nat8)` は、1998 行目に続く、同じインスタンスの2つ目の定義である。メソッドの型は `Int8` で、`Nat8` のインスタンスとしては間違っている。捨てられるので、誰も気付かない。`Int8` の正しい定義は、その次（2046 行目）にある。標準ライブラリと例には、この形はない（本体のファイルごとに、同じ `instance` の行が2つあるかを `grep` で見た）。

## 期待する動き

2つ目の定義がエラーになる。文面は、インターフェースが宣言しないときと同じ `Instance overlaps.` がよい、と考える。`Pervasive.zum` の2つ目の `Remainder(Nat8)` は、消す。

## 経緯

- #258 で、`lib/CombiningPass.ml` の名前でたどる所を表にするときに見つけた。#258 は、この振る舞いを変えない。`test-programs/suites/008-typeclasses/030-instance-of-the-interface-defined-twice-in-the-body-is-the-first` が、いまの振る舞いを固定している。直すときは、このテストを、エラーのテストに変える。
- `lib/CombiningPass.ml` の `parse_def` は、名前のある定義については、先の定義と同じかを比べる。インスタンスについては、インターフェースにあれば、比べずに飛ばす。
