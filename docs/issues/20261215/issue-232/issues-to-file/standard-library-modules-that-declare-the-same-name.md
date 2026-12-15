標準ライブラリの length、storeNth、getSpan、getSpanMut、writeByte は、2つのモジュールが同じ名前で公開していて、両方を取り込むには as が要る

## いま困っていること

標準ライブラリの2つのモジュールが、同じ名前を公開している。1つのモジュールが両方を同じ名前で取り込むと、2つ目の取り込みで止まる。`length` で試すと、``Colliding imports: a declaration with name `length` has already been imported.`` が出る。

| 名前 | 公開するもの |
|---|---|
| `length`、`storeNth`、`getSpan`、`getSpanMut` | `Standard.Buffer` の関数（`Buffer[T]` を受け取る）と、`Standard.String` の関数（`String` を受け取る） |
| `writeByte` | `Standard.IO` の型クラス `ByteOutputStream` のメソッドと、`Standard.StringBuilder` の関数（`StringBuilder` を受け取る） |

標準ライブラリ自身も、`as` で別の名前にして取り込んでいる。`standard/src/String.zum` の `length as bufLength`、`storeNth as bufStoreNth`、`getSpan as bufferGetSpan`、`getSpanMut as bufferGetSpanMut` と、`standard/src/IO/Terminal.zum` の `writeByte as sbWriteByte` である。

一覧は、issue #232 の観察のスクリプト（`docs/issues/20261215/issue-232/observations/list-the-names-that-two-modules-of-the-standard-library-both-declare.py`）が出す。interface の宣言の行を拾う。取り込んで止まることは、`length` だけで確かめた（同じディレクトリの `record-the-observations-before-and-after-the-rename.sh` の 7 節）。

## 変えること

どれかを選ぶ。

- A. いまのままにする。両方を使うモジュールは `as` を使う。
- B. 名前を変えて、重ならないようにする。触るのは、2つのモジュールの interface と本体、それを取り込む標準ライブラリのソースとテストである。
- C. `writeByte` は、`StringBuilder` に `ByteOutputStream` のインスタンスを与えて、関数を消す。メソッドが、`StringBuilder` にも使えるようになる。
- D. A、B、C のどれかに加えて、上のスクリプトを CI の検査にして、新しい重なりを見張る。重なりを残すなら、残す名前を記録に載せて、それ以外を断る。

## 所有者の判断が要ること

標準ライブラリの公開する名前の方針である。利用者に見える違いは、両方を取り込むときに `as` が要るかどうかと、いまの名前を使うプログラムが断られるかどうかである。B と C は、いまの名前を使うプログラムを断ることがある。

推奨は、`length`、`storeNth`、`getSpan`、`getSpanMut` を A にし、`writeByte` を C にし、D を足すことである。4つは、引数の型が違う、同じ働きの関数である。名前が揃っているほうが、覚えやすい。`writeByte` は、issue #232 の `equal` と同じく、型クラスのメソッドと関数が同じ名前を持つ形である。D の検査があれば、意図しない重なりが、新しく入ったときに分かる。

試していないこと。B の名前の案、C のインスタンス、D の検査を CI に足すことは、試していない。

## 経緯

issue #232（`Standard.Order` の関数 `equal` と `Standard.Equality` のメソッド `equal` の名前の重なり）の計画で、標準ライブラリのすべての interface の名前を調べて見つけた。issue #232 は、`Standard.Order` の関数の名前を `compareReturnsEqual` に変えて直す。この5つは、その PR の範囲の外に置いた。
