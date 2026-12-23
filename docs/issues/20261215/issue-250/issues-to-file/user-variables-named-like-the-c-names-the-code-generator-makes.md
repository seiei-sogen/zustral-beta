生成する C の名前（`tmp1`、`mono_14` など）と同じ名前の変数を書くと、C コンパイラのエラーになる

2026-12-23 に、下の案 B を入れた。C の一時変数は `_tmp<番号>` になり、C01 の形は通る。`tmp1` という変数を内側のブロックで分解すると、エラーなしに間違った値を読む形と、二重解放になる形も、これで直った（`test-programs/suites/009-names/021-variable-destructured-in-an-inner-block-under-the-name-of-a-c-temporary`）。残りの重なりには、C コンパイラのエラーで止まる形（C のマクロの `linux` と `NULL`、関数として呼ぶ `mono_14` など）と、エラーなしに間違った値で動く形がある。後の形は、`docs/issues/20261223/temporaries-of-the-generated-c-hidden-by-a-variable-of-the-user/issues-to-file/variables-named-like-a-c-name-that-silently-change-a-value.md` にある。どこまで直すかは、`docs/issues/20261223/questions-that-wait-for-the-owner-with-explanations-and-options.adoc` の「利用者の名前と C の名前の重なり」で、所有者に聞いている。以下は、直す前に書いた下書きである。

## 起きること

C の生成（`lib/CodeGen.ml`）は、Zustral にない名前を C に作る。`case` と分解の値を入れる C の変数 `tmp<n>`（`new_variable`）、関数の `decl_<n>`、`mono_<n>`、`meth_<n>`、型の `mono_<n>` である。利用者の変数の名前は、C の予約語を逃がすほかは、書いたとおりに C に出る（`gen_ident`、`lib/CIdent.ml` の `render`。`zustral_prefix` は空の文字列である）。どちらも英字で始まるので、利用者は同じ名前を書ける。書くと、Zustral の検査は通り、C コンパイラが止まる。`C Compiler Error` で、位置は出ない。

- `case` の後で `let tmp1: Int32 := 4;` を宣言する。C の `tmp1` は、`case` の値を入れる変数である。`conflicting types for 'tmp1'` になる。
- `printLn` を呼ぶ関数で、`let mono_14: Int32 := 4;` を宣言する。C の `mono_14` は、`printLn` の `Int32` の実体である。`called object 'mono_14' is not a function or function pointer` になる。

issue #250（無名の借用が作る参照の名前 `i_tmp_ref1`）と同じ種類の重なりである。#250 の直し方（脱糖が作る名前を `_` で始める）は、この形には効かない。名前を作るのが C の生成で、関数と型の名前はファイルのスコープにあるからである。C は、ファイルのスコープで `_` から始まる名前を予約している。

## 再現

base `d19e4bc1` でビルドしたコンパイラで試した。C コンパイラは、nix の gcc 12.2.0 と、nix の外の gcc 13.3.0 である。プログラムは、`docs/issues/20261215/issue-250/observations/programs/` の `C01VariableNamedLikeTheCVariableOfACase.zum` と `C02VariableNamedLikeACFunctionItCalls.zum` である。

```
module body C01VariableNamedLikeTheCVariableOfACase is
    function main(): ExitCode is
        let o: Option[Int32] := Some(value => 3);
        case o of
            when Some(value: Int32) do
                printLn(value);
            when None do
                skip;
        end case;
        let tmp1: Int32 := 4;
        printLn(tmp1);
        return ExitSuccess();
    end;
end module body.
```

```
module body C02VariableNamedLikeACFunctionItCalls is
    function main(): ExitCode is
        let mono_14: Int32 := 4;
        printLn(mono_14);
        return ExitSuccess();
    end;
end module body.
```

`zustral compile C01VariableNamedLikeTheCVariableOfACase.zum --entrypoint=C01VariableNamedLikeTheCVariableOfACase:main --output=./c01` は、`C Compiler Error` で、C コンパイラの最初のエラーは `conflicting types for 'tmp1'; have 'au_int32_t' {aka 'int'}` である。C02 は、`called object 'mono_14' is not a function or function pointer` である。`mono_14` の番号は、組み込みのモジュールが変わると動く。

`decl_<n>`、`meth_<n>`、型の `mono_<n>`、実行時の名前（`au_int32_t` など）でも、同じ作りで起きると読んだ。試していない。

## 期待する動き

利用者の変数の名前は、生成する C の名前と重ならない。

## 所有者の判断が要ること

直し方は、生成する C のすべての利用者の名前を変える。`--target-type=c` の出力が変わる。

- 案 A。利用者の名前に、C で接頭辞を付ける（`zustral_prefix` を空でなくする）。生成する名前は、その接頭辞で始めない。ファイルのスコープでも効く。生成する C の名前が、どれも変わる。`Foreign_Import` の外部の名前は、変えない。issue #168（`zustral_prefix` の名前を変えるか、消すか）と関わる。
- 案 B。局所変数の `tmp<n>` だけを、利用者が書けない形（`_` と小文字で始まる形）にする。関数と型の名前は、ファイルのスコープなので、この形にできない。C01 の形だけが直る。

推奨は案 A である。C02 の形まで直る形は、これだけだからである。ただし、利用者の名前のすべてに効くので、どの段で接頭辞を付けるかを決めてから直す。

## 経緯

- issue #250 の計画を書く前の観察で見つけた（`docs/issues/20261215/issue-250/implementation-plan.adoc` の「現状」の表の C01 と C02）。#250 の修正とは関係がなく、#250 を直した後のコンパイラでも同じ結果である。
- 関連: #92（C の予約語と同じ名前の欄）、#137（同じ名前の借用を2回書くと C で失敗する）、#168。
