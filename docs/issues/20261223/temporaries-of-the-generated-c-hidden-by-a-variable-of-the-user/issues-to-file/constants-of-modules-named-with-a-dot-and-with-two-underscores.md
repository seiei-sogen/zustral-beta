モジュール `A.B` と `A__B` に同じ名前の定数があると、エラーなしに片方の値になる

> 直した（2026-12-23）。定数の C の名前を、関数と同じく、宣言の番号の名前にした。`test-programs/suites/009-names/022` が固定する。前後のコンパイラで、リポジトリの 3347 本のプログラムの C を比べた。定数の名前を付け替えると、違うのは、このテストだけだった。

## 起きること

定数は、C のマクロ `<モジュール>____<名前>` になる。モジュールの名前の `.` は `__` に置き換わる（`lib/CodeGen.ml` の `gen_module_name`）。だから `A.B` の `c` も、`A__B` の `c` も、`A__B____c` になる。後の `#define` が前の値を上書きする。gcc の警告 `"A__B____c" redefined` は、利用者に届かない。

07d6b1d のコンパイラでも、同じ結果である。モジュール `M` の定数 `a____b` と、モジュール `M____a` の定数 `b` も、同じ名前になり、どちらも後の値になる。

## 再現

- `AB.zui`: `module A.B is constant c: Int32; end module.`
- `AB.zum`: `module body A.B is constant c: Int32 := 1; end module body.`
- `A_B.zui`: `module A__B is constant c: Int32; end module.`
- `A_B.zum`: `module body A__B is constant c: Int32 := 2; end module body.`
- `Test.zum`:

```
import A.B (c as x);
import A__B (c as y);
module body Test is
    function main(): ExitCode is
        printLn(x);
        printLn(y);
        return ExitSuccess();
    end;
end module body.
```

`zustral compile AB.zui,AB.zum A_B.zui,A_B.zum Test.zum --entrypoint=Test:main --output=./x && ./x` は、`1` と `2` ではなく、`2` と `2` を出力する。

## 期待する動き

別のモジュールの定数は、C でも別の名前になる。関数と型は、番号の名前（`decl_<番号>`、`mono_<番号>`）なので重ならない。定数も番号の名前にすれば直る。
