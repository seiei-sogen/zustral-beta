中身を隠したレコード（`RootCapability` を含む）を、別のモジュールから構成子で作れる

> 直した（2026-12-23）。型エラーで断る。記録は、1つ上のディレクトリにある。

## 起きること

インターフェースで `type T: Linear;` のように中身を隠したレコードを、別のモジュールから、構成子で作れる。組み込みの `RootCapability` も作れるので、能力（capability）で権限を絞る仕組みが破れる。

欄を読む形、分解する形、ポインタ越しに欄を読む形、隠した union を `case` で開く形と、その case を取り込む形は、断られる。断られないのは、レコードの構成子だけである。

## 再現

master の `07d6b1d` で、次のプログラムが通り、`forged` と出力する。

```
module body Forged is
    function main(): ExitCode is
        let r: RootCapability := RootCapability(value => nil);
        surrenderRoot(r);
        printLn("forged");
        return ExitSuccess();
    end;
end module body.
```

```
zustral compile Forged.zum --entrypoint=Forged:main --output=forged && ./forged
```

利用者のモジュールの隠したレコードも同じである。別名を付けて取り込んだ名前、型引数のあるレコード、`let`、引数、`return`、定数の値、別の構成子の引数の、どの位置でも作れる。

## 期待する動き

中身を隠した型のレコードは、宣言したモジュールの外では、構成子で作れない。位置の付いたコンパイルエラーになる。

```
The type `RootCapability` is not a public record and so cannot be constructed.
```

## 直した方法

型の定義（レコードの欄、union の case）がそのモジュールから見えるかの規則を、`definition_of_type_is_visible_in_module` の1か所に置いた。欄を読む形、ポインタ越しに読む形、分解、`case` の4か所にあった写しを、この関数に替えた。レコードの構成子の検査（`augment_record_constructor`）も、引数を欄と比べる前に、同じ関数で調べる。

記録は `docs/issues/20261223/opaque-record-constructed-outside-its-module/fix-plan.adoc` にある。

## 経緯

2026-12-23 に、判断のいる項目を調べているときに見つけた。`lib/Env.ml` の `get_callable` は、取り込む側のモジュールの名前を受け取りながら、`let _ = importing_module_name` で捨てていた。
