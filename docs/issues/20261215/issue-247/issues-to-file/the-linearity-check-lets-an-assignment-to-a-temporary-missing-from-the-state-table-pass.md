線形性の検査は、一時変数への代入（`TAssignTmp`）の代入先が状態の表になくても、黙って通す

## いま困っていること

線形性の検査（`lib/LinearityCheck.ml`）の `check_stmt` の `TAssignTmp` の枝は、代入先の名前を `get_entry` で状態の表から引く。表になければ（`None`）、表をそのまま返す。

#247 で、式が使う名前は、表になければ内部エラーになる（`get_entry_or_fail` と同じ ``variable `x` not in state table`` の文面）。束縛を表に入れ忘れると、その変数の最初の使用で分かる。#247 の後は、一時変数への代入の代入先だけが、同じ入れ忘れを黙って通す。

- 型検査が `TAssignTmp` を作るのは、`while` の条件だけである（`lib/LiftControlPass.ml` の `Ast.AWhile` の枝）。代入先は、同じブロックで `while` の前に置く `LetTmp` の一時変数である。線形性の検査は、`TLetTmp` の枝で、それを表に入れる。型検査の `augment_assign_tmp`（`lib/TypingPass.ml`）も、`get_temporary_type` で代入先を引き、なければ内部エラーにする。コードを読む限り、いまのプログラムは、`None` の枝に来ない。
- この枝を実行するのは、`test/UnexecutedCheckerTest.ml` の `test_assign_temporary` の最後の行である。表にない代入先を `Ok` と固定し、理由を「A name not in the table is not a variable whose use is checked.」と書く。#247 の後の作り（表にない名前は内部エラー）と、逆のことを言っている。

## 変えること

- `TAssignTmp` の枝で、代入先を、表になければ内部エラーにする引きで引く。#247 が足す `get_state_row_or_fail`（または `get_entry_or_fail`）を使えば、内部エラーを出す行は増えない。
- `test_assign_temporary` の最後の行を、内部エラーの文面を確かめる形に変え、コメントを直す。
- 利用者に見える振る舞いは、変わらない見込みである。

## 経緯

- #247 の計画（`docs/issues/20261215/issue-247/implementation-plan.adoc`）の「別の issue にするもの」である。#247 は、式が使う名前だけを対象にした。この枝は式の名前ではなく、テストが `Ok` を固定しているので、#247 の PR では変えなかった。
- `None -> tbl` の枝は、上流 Austral から来た。上流の最後のコミット `5434a7a8` の `TAssignTmp` の枝も、同じである。`Ok` を固定するテストの行は、`f1e4032f`（PR #136）の版に、もうある。
- 試したこと。2026-12-23 に、代入先を `get_entry_or_fail` で引くコンパイラを、#247 の後の木の写しで作った。スイートの全件と、コマンドラインのテストが通り、乱数で作った 4000 本のプログラムの結果も変わらなかった。落ちたのは、`Ok` を固定する `test_assign_temporary` だけである。
- 試していないこと。標準ライブラリと `examples/` は、通していない。
