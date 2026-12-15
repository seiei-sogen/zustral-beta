`case` の `when` は、書いた順でなく、union が case を宣言した順に検査されるので、後に書いた `when` のエラーが先に出る

## 起きること

`case` 文の2つの `when` の両方にエラーがあると、コンパイラは、union が先に宣言した case の `when` のエラーを出す。書いた順に1つ目の `when` のエラーではない。

`Option` は、`None` を先に、`Some` を後に宣言している（`lib/builtin/Pervasive.zui`）。下のプログラムでは、`when Some` を先に書いたのに、8 行目の `when None` の本体のエラーが出る。

原因は、`lib/TypingPass.ml` の `augment_case` が、`group_cases_whens` で `when` を union の case の順に並べ替えてから、`augment_whens` で1つずつ検査することである。

## 再現

master（`d19e4bc1`）でビルドしたコンパイラで試した。

```
module body WhenOrder is
    function main(): ExitCode is
        let option: Option[Int32] := Some(value => 3);
        case option of
            when Some(value: Int32) do
                let first: Int32 := true;
            when None do
                let second: Int32 := false;
        end case;
        return ExitSuccess();
    end;
end module body.
```

```
$ zustral compile WhenOrder.zum --entrypoint=WhenOrder:main --output=when-order
Error:
  Title: Type Error
  ...
    From: line 8, column 16
    To: line 8, column 43
  Description:
    Cannot cast to `Int32` from `Bool`
```

## 期待する動き

書いた順に1つ目の `when` のエラー（6 行目の `let first`）が出る。

## 経緯

- issue #245（`for` の変数と `case` の束縛を、宣言と同じ名前なら断る）の計画で、宣言との重なりを検査する場所を比べていて、見つけた。`when` ごとに検査する置き方では、この順を受け継いで、後に書いた `when` の本体のエラーが、先に書いた `when` の束縛の重なりより先に出た。#245 の計画は、`case` 文の頭で、書いた順に、すべての束縛を検査する置き方を選んだので、#245 の修正はこの順に頼らない。
- 観察は `docs/issues/20261215/issue-245/observations/` の C07、C08、C09 である。
- 試していないこと。`augment_whens` は、`when` から次の `when` へ、局所の表と名前の供給（`Supply.t`）を引き継ぐ。検査の順を変えると、生成する C の名前の番号が変わるかもしれない。
