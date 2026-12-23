取り込む関数の戻り値に `Span` を書くと、コンパイラは受け付けるが、生成した C がコンパイルできない

## 起きること

`Foreign_Import` の関数の戻り値に、`Span[T, Static]` か `Span![T, Static]` を書くと、Zustral のコンパイラはエラーを出さない。生成した C が、C コンパイラのエラーになる。関数を呼ばなくても起きる。

コミット 07d6b1d と、統合した木（ad604e67）で、同じ結果だった。要素の型には関係しない（`Int32` と `Decimal[7, 2]` で見た）。

## 再現

```
pragma Unsafe_Module;

module body Test is
    pragma Foreign_Import(External_Name => "c_function");
    function readCounts(): Span[Int32, Static] is
    end;

    function main(): ExitCode is
        return ExitSuccess();
    end;
end module body.
```

`zustral compile Test.zum --entrypoint=Test:main --target-type=c --output=out.c` は通る。`gcc -fwrapv -c out.c` は、次のエラーになる。

```
error: incompatible types when returning type 'au_int32_t *' {aka 'int *'} but 'au_span_t' was expected
```

## 原因

`lib/ForeignType.ml` の `check_ty` は、引数と戻り値を区別せずに、`Span` を C のポインタにする。引数なら、スパンから先頭のポインタを取り出せばよい。戻り値では、C の関数がポインタだけを返すので、スパンの長さが分からない。

## 期待する動き

戻り値の `Span` を、型検査で断る。文面は、ほかの使えない型と同じ `ImportDisallowedType` でよい。C から長さの分からない領域を受けるときは、`Address` で受ける。

## 経緯

#82 のレビューで見つけた。
