提案・判断: `case` と `if` の枝にエラーが2つあるとき、書いた順に1つ目のエラーを出すか

## いま困っていること

型の検査は、最初に見つけたエラーを1つ出して止まる。枝を検査する順は、書いた順とは限らない。だから、2つの枝の両方にエラーがあると、後に書いた枝のエラーが出ることがある。

- `case` は、`when` を、union が case を宣言した順に検査する。`Option` は `None` を先に宣言している（`lib/builtin/Pervasive.zui`）ので、`when Some` を先に書いても、`when None` のエラーが出る。`lib/TypingPass.ml` の `augment_case` が、`group_cases_whens` で並べ替えてから検査するからである。
- `if` は、`else` の枝を先に検査する。

どちらのプログラムも、断られることは同じである。困るのは、上から順に直したい人が、下の枝のエラーを先に見ることだけである。1つ直してコンパイルし直せば、もう1つが出る。

`lib/TypingPass.ml` のコメントは、`if` の `else` を先に検査することを挙げて、「Which of two errors is reported depends on the order, so it stays.」と書いている。いまの順は、承知のうえで残したものである。だから、不具合としては扱わない。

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

出るのは、8 行目の `let second` のエラー（``Cannot cast to `Int32` from `Bool` ``）である。

```
module body IfOrder is
    function main(): ExitCode is
        let flag: Bool := true;
        if flag then
            let first: Int32 := true;
        else
            let second: Int32 := false;
        end if;
        return ExitSuccess();
    end;
end module body.
```

出るのは、7 行目の `let second` のエラー（同じ文面）である。

## 変えること

選ぶ案による。変えるなら、触るのは `lib/TypingPass.ml` の `augment_case`（`augment_whens` に渡す順）と `augment_if`、それに上のコメントである。

検査は、局所の表と名前の供給（`Supply.t`）を、枝から枝へ引き継ぐ。順を変えると、生成する C の名前の番号が変わるかもしれない。試していない。

## 所有者の判断が要ること

- 案1（推奨）: 変えない。断られるプログラムも、生成する C も、変わらない。上の困りごとは残る。`case` と `if` は、いまどちらも、書いた順を約束していない。
- 案2: `case` と `if` の両方を、書いた順に検査する。書いた順に1つ目の枝のエラーが出る。
- 案3: `case` だけを書いた順にする。`if` との違いが新しくできる。

案1を推す理由は、利用者の損が、エラーを見る順だけだからである。案1なら、この issue は立てなくてよい。

## 経緯

- issue #245（`for` の変数と `case` の束縛を、宣言と同じ名前なら断る）の計画で、検査を置く場所を比べていて、見つけた。#245 の修正は、`case` 文の頭で、書いた順に、すべての束縛を検査するので、この順に頼らない。
- 観察は `docs/issues/20261215/issue-245/observations/` の C07、C08、C09 である。
