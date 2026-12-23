# コンパイラの流れ

この文書は、ソースから C のプログラムができるまでの段を、順にたどる。言葉は `CONTEXT.md` の「コンパイラ」の節に従う。

## 全体

![コンパイラの流れ](pipeline.png)

図の元は `docs/pipeline.dot` である。`docs/` で `make` を実行すると、`pipeline.png` を作り直す。

段の型と、流れの全体の型は、`lib/Pipeline.mli` に1か所にまとめてある。各段のモジュールは、入口の関数にこの型を付ける。段の型を変えるときは、このファイルを変える。ビルドが、合わなくなった箇所を挙げる。

例外は、return の検査、線形性の検査、評価順の固定である。この3つは、返す型（`ReturnCheck.returning_module`、`LinearityCheck.checked_module`、`EvaluationOrderOfModule.ordered_module`）を自分のモジュールで定義する。`lib/Pipeline.mli` はその型を名指しするので、これらのモジュールが `Pipeline` の型を名指しすると、依存が輪になる。そこで、3つの段は自分のインターフェースに型を書き、`lib/Compiler.ml` が `Pipeline.check_returns`、`Pipeline.check_linearity`、`Pipeline.fix_evaluation_order` の型を付けて使う。型が食い違えば、そこでビルドが止まる。

流れの全体は、次の2つの関数である。どちらも `lib/Compiler.ml` にある。

```ocaml
type compile = module_source list -> entrypoint option -> c_program Outcome.t
type check = module_source list -> unit Outcome.t
```

- `module_source` は、1つのモジュールのソースである。インターフェースと本体の2つか、本体だけである。それぞれ、ソースの文字列とファイル名を持つ。ファイルを読むのは、呼ぶ側（`cli/CliEngine.ml`）である。呼ぶ側は、UTF-8 でないファイルを、Parse Error で断る（#227）。
- `entrypoint` は、モジュールの名前と、その中の関数の名前の組である。
- `Outcome.t` は、`('a, Outcome.errors) result` である。失敗は値で返る。`Outcome.errors` は、1 個以上のエラーの並び（`zustral_error * zustral_error list`）である。失敗したのにエラーがない、という値は作れない。
- `compile` は、組み込みモジュール（`Zustral.Pervasive`、`Zustral.Memory`、`Zustral.Decimal` の順）をコンパイルし、渡されたモジュールを順にコンパイルし、最後に1回だけ仕上げ（`finish`）を行う。
- `check` は、コマンドラインの型検査だけのモードが使う。仕上げを行わない。

1つのモジュールは、`compile_mod` が段を順につなぐ。つなぎ方は `Outcome.Syntax` の `let*` である。最初の失敗で止まる。モジュールの名前が分かった後の段が返したエラーには、`lib/Compiler.ml` がその名前を付ける（`in_module`）。

## 段の型を読む

段の型から、次のことが読める。

- `Outcome.t` を返す段は、失敗しうる。評価順の固定だけは、失敗しないので、`Outcome.t` を返さない。
- `env` を返す段は、環境を変える。抽出、本体の取り出し、単相化である。
- `Supply.t` を引数で受け取る段は、番号の元から番号を取る。脱糖、型検査、C の生成である。`lib/Compiler.ml` は `Env.with_supply` で環境から番号の元を取り出して渡し、段が返した番号の元を環境に戻す。抽出と単相化は、引数では受け取らない。環境の中の番号の元から、宣言の id と単相の id を取る。
- 検査の段は、検査を通ったことを表す抽象型を返す。`ReturnCheck.returning_module` と `LinearityCheck.checked_module` である。作れるのは検査の関数だけである。次の段はこの型を受け取るので、検査を飛ばすことも、順序を入れ替えることもできない。評価順の固定も、同じ理由で、自分だけが作れる抽象型 `EvaluationOrderOfModule.ordered_module` を返す。

## 構文解析

```ocaml
type 'tree parse = string -> string -> 'tree Outcome.t
```

モジュールは、インターフェースのファイル（`.zui`）と本体のファイル（`.zum`）に分かれる。本体だけのモジュールもある。`lib/ParserInterface.ml` の `parse_module_int` と `parse_module_body` が、それぞれを構文木（`Cst`）にする。引数は、ソースの文字列とファイル名である。

構文解析の後、`lib/Compiler.ml` は、インターフェースと本体に、`Zustral.Pervasive` の取り込みを足す。`Zustral.Pervasive` そのものには足さない。

## 結合

```ocaml
type combine = env -> concrete_module_interface -> concrete_module_body -> Combined.combined_module Outcome.t
type combine_body = env -> concrete_module_body -> Combined.combined_module Outcome.t
```

`lib/CombiningPass.ml` の `combine` が、インターフェースと本体を1つのモジュールにまとめる。宣言の公開の範囲は、インターフェースに現れるかどうかで決まる。本体だけのモジュールは `body_as_combined` が扱い、すべての宣言を公開にする。

結合は、取り込みを解決し（`lib/ImportResolution.ml`）、名前を修飾する。文と式は、抽象構文木（`Ast`）になる（`lib/AbstractionPass.ml`）。

安全なモジュール（`pragma Unsafe_Module;` のないモジュール）に書けないもののうち、`Zustral.Memory` からの取り込みと `@embed` の式は、この段で拒む。外部の関数の宣言（`Foreign_Import`）と、C へ公開する関数（`Foreign_Export`）は、型検査が拒む（issue #161）。`@embed` は、任意の C の式を任意の型の値にするので、安全なモジュールで使えると、型検査と線形性の検査の保証が成り立たない。取り込みの表（`Imports.import_map`）が、取り込む側のモジュールの種類を持つ。`@embed` の式を抽象構文木にする所が、それを見る。組み込みモジュールも、`@embed` を使うので、安全でないモジュールである。

## return の検査

```ocaml
type check_returns = Combined.combined_module -> ReturnCheck.returning_module Outcome.t
```

`lib/ReturnCheck.ml` の `check_ends_in_return` が、関数とメソッドの本体が、`return` 文か `Abort` の呼び出しで終わることを確かめる。確かめるのは、文の形だけである。最後の文が `if` なら2つの枝の、`case` ならすべての枝の、`borrow` なら本体の、最後の文を見る。`else` のない `if`、`while`、`for` で終わる本体は、通らない。条件が偽のときや、ループが1回も回らないときに、`return` を通らないからである。条件が必ず真になるループも通らない。後ろに `return` 文か `Abort` の呼び出しを書く。`Abort` の呼び出しと認めるのは、その名前の変数が有効範囲にないときだけである。引数、`let`、分解、`case` の束縛、`borrow` 文が付けた名前を、本体をたどりながら集める。型検査は、呼び出しの名前と同じ名前の変数を、宣言より先に呼ぶ（`TypeCheckExpr.augment_call`）。その呼び出しは関数ポインタの呼び出しで、戻ってくる（issue #157）。外部から取り込む関数（`Foreign_Import`）は、本体がないので調べない。公開する関数（`Foreign_Export`）は、調べる。

## 脱糖

```ocaml
type desugar = Supply.t -> ReturnCheck.returning_module -> (SmallCombined.combined_module * Supply.t) Outcome.t
```

`lib/DesugaringPass.ml` の `desugar` が、文と式を、後の段が受け取る小さな言語に書き換える。3つの書き換えを順に行う。

1. 制御の持ち上げ（`lib/LiftControlPass.ml`）。出力は `AstLC` である。
2. パス式の書き換え（`lib/DesugarPaths.ml`）。出力は `AstDP` である。
3. 無名の借用の書き換え（`lib/DesugarBorrows.ml`）。出力は `AstDB` である。

無名の借用は、それを書いた文を包む `borrow` 文になる。借用は、その文が終わると終わる。レコードを分解する `let` は、後に続く文を本体として持つ。値に無名の借用があるときは、値を一時変数に入れる文を作り、その文だけを包む。借用は、値を計算し終えたところで終わり、本体には及ばない。変数を1つ宣言する `let` と同じである。

制御の持ち上げは、1つの文の式を、別々の文へ分けることがある。`for` では、下限と上限を分ける。代入では、右辺を、左辺の添字の式から分ける。分けた後は、無名の借用が、分けた文ごとに別の `borrow` 文に包まれ、その文が終わると終わる。そこで、持ち上げの前に、元の文で、持ち上げが別の文へ分ける式を、1つの式の被演算子と同じに扱う（`lib/ExpressionsLiftedApartShareNoMutablyBorrowedVariable.ml`、issue #192）。片方の式が変数を書き込みで借用するなら、もう片方の式は、その変数を使えない。読むことも、借用することもできない。関数ポインタの変数を呼ぶ `f(1)` も、その変数を読む（issue #216）。借り直しの `&~x` も、書き込みの借用に数える。書き込みの借用に数えるのは、`&!x` と `&~x` だけである。書き込みの参照や書き込みのスパンを、値として渡す式（`bump(r)`）と、`&(r->n)` で渡す式は、この段では数えない。この段の文には型がなく、読み取りの参照を渡す同じ形の式と区別できないからである。その形は、型の付いた後に、線形性の検査が断る（下の「線形性の検査」、issue #217）。`for i from r->n to bump(r)` は、そこでエラーになる。代入では、右辺と、左辺の添字の式の全体を比べる。左辺の添字どうしは1つの文に残るので、線形性の検査が調べる。`for i from c.n to bump(&!c)` と `s[i] := bump(&!i)` は、エラーである。エラーの文面は、線形性の検査のものを使う。新しい文面はない。もう片方の式が変数を読むなら、書き込みで借用されている変数を読むエラー（線形性の検査の規則 2）になる。パスや `&x` で読むときも、線形の変数を消費するときも、そうなる。もう片方の式も `&!x` か `&~x` で借用するなら、`borrow` 文のエラー（規則 5）になる。1つの式に `c.n` と `&!c` を書くと、`borrow` 文のエラーになる。そのときとは、文面が違う。文は、書いた順に調べる（`lib/ExpressionsLiftedApartOfEveryStatementShareNoMutablyBorrowedVariable.ml`）。規則を破る文がいくつかあれば、最初の文がエラーになる。代入される変数は数えない。`x := f(&!x)` と `c.n := bump(&!c)` は通る。代入先は読まれないので、評価の順で結果が変わらない。

脱糖が出す利用者のエラーは、この借用のエラーと、定数の値の中の借用のエラーである。定数の値の中の借用は、借用を包む文がないので、エラーになる。

## 抽出

```ocaml
type extract = env -> SmallCombined.combined_module -> (env * Linked.linked_module) Outcome.t
```

`lib/ExtractionPass.ml` の `extract` が、宣言を環境に登録し、シグネチャの型を読む。最初に、モジュールのすべてのレコードと union の id を、環境から予約する。シグネチャの型は、宣言を登録する前に読むが、名前のある型は、予約した id を持てる。後の段は、その id で宣言を取り出す。関数とメソッドの本体は、まだ登録しない。出力の `Linked` では、宣言が、環境の中の id を持つ。

## 型検査

```ocaml
type check_types = env -> Supply.t -> Linked.linked_module -> (Tast.typed_module * Supply.t) Outcome.t
```

`lib/TypingPass.ml` の `augment_module` が、文と式に型を付ける。出力は `Tast` である。借用の領域の番号を、番号の元から取る。

`let` が宣言する変数は、初期値を代入する文が終わるまで、値を持たない。字句環境（`lib/LexEnv.ml`）は、その間、変数に「初期値を待っている」という印を付ける。名前は取られているが、変数は見つからない。初期値の式からも、初期値の中の無名の借用やパスからも、宣言している変数は見えない（issue #154）。

式の型検査の入口は、`lib/TypeCheckExpr.mli` の3つである。

- `infer` は、式から型を求める。
- `check` は、式が、与えた型を持つことを確かめる。
- `check_annotated` は、型注釈（`e : T` と `let x: T := e`）の位置と、代入の右辺で使う。代入は、左辺の型を、右辺の型注釈として扱う（issue #30）。`check` と違う点は2つある。整数と浮動小数点数のリテラルに、注釈の型へのキャストの節を付ける。整数は、その型に収まらなければエラーである。書き込みの参照を、同じ型と領域の読み取りの参照に変える。これも、キャストの節になる。同じ型と領域の書き込みの参照は、そのまま受ける（issue #133）。書き込みの参照は線形なので、元の変数は、これで使い終わる。ほかの式が注釈の型を持たなければ、キャストが無効だというエラーになる。

型変数は、型の照合での扱いを自分で持つ（`lib/Type.mli` の `type_var_matching`）。扱いは2つある。

- `StandsForItself`（それ自身を表す）。宣言されたとおりの型、つまりシグネチャと本体の中の型引数である。宣言の中では、型引数は1つの決まった型で、それ自身とだけ同じである。照合は、これを束縛しない。束縛すると、本体が、1つの型引数のときだけ正しければ通ってしまう（issue #151）。
- `BoundAtUse`（使う所で束縛される）。宣言を使う所での、シグネチャの型の中の型引数である。照合は、これを、使う側の型に束縛する。

束縛するかどうかを決めるのは、`TypeMatch.try_match_type_var` の1か所である。宣言を使う所は、シグネチャの型を `SignatureTypeAtUse.signature_type_at_use` に通してから、`match_type` に渡す。使う所は、次のとおりである。新しい所を足すときに、これを通し忘れると、型引数は束縛されず、正しいプログラムが型エラーになる。誤ったプログラムが通ることはない。

- 関数とメソッドの呼び出し、レコードと union の構築（`TypeCheckExpr.augment_callable`）。
- 汎用の関数を、関数ポインタとして使う所（`augment_variable`）。
- インスタンスを探す所（`TypeMatch.try_get_instance_among`）。
- レコードの欄を読む所、レコードの分解、`case` 文。宣言された型を値の型と照らして、型引数を取り出す。

汎用の関数が自分を呼ぶと、呼ぶ側の `T` はそれ自身を表し、呼ばれる側の `T` は使う所で束縛される。2つは別の型変数で、呼び出しは、呼ばれる側の `T` を呼ぶ側の `T` に束縛する（issue #156）。インスタンスの型引数は、型クラスを出どころとして持つ。同じ型クラスの2つのインスタンスが、型引数に同じ名前を付けていても、片方がもう片方のメソッドを呼ぶときに、同じように区別される。

本体の中の2つの型を比べる所では、束縛は起きない。どちらの型の型変数も、それ自身を表すからである。`expect_same_type` と `expect_value_of_type` は、この比較に使う。型が違えば、2つの型の全体を挙げて、型が合わないと報告する。本体の中の比較は、次の所にある。

- `return` の値、分解の束縛、`check` に渡した型。
- 型注釈の位置（`let` の型と `e : T`）と、代入の右辺。
- 関数ポインタの呼び出しの引数と、その呼び出しの型。関数ポインタは、自分の型引数を持たない。呼び出しの型は、関数ポインタの型の戻り値の型そのものである。
- 比較の2つの辺と、算術の演算子の2つの辺。片方だけが数値リテラルのとき、リテラルは、もう片方の型になる。その型が型変数なら、エラーである。型変数の位置には、リテラルを書けない（issue #25）。単項のマイナス（`-x`）は、被演算子の型を持つ。型変数の型の値は、型変数に `TrappingArithmetic` の制約があれば受け付ける。単相化が、その型変数に与えられた型が符号付きの整数型か浮動小数点数型であることを確かめる（issue #26、#162）。

  片方の辺が Decimal で、もう片方が自分で型の決まらない式なら、比較と `+` と `-` では、Decimal の型がその式の中へ届く（`infer_operands`、issue #76）。自分で型の決まらない式は、`lib/ExpressionWhoseTypeThePlaceDecides.ml` が答える。規則は `docs/decimal.md` の4.3節にある。`amount + (if premium then 0.05 else 0)` の枝は、`amount` の型になる。整数型と浮動小数点数型は、式の中へは届かない。Decimal どうしの `+` と `-` は、型クラスのメソッドではなく、`TDecimalAdditive` の節になる（`lib/ArithmeticOnDecimals.ml`）。

  `*` では、相手の Decimal の型は届かない。自分で型の決まらない式は、Decimal の隣では、型が届かない位置にある（`docs/decimal.md` の3.2節、issue #77）。その中のリテラルは、`infer_argument_without_type_of_place` が、括弧、単項のマイナス、`if` 式の枝を通して型を付ける。整数のリテラルは `Decimal[値の桁数, 0]` になり、ほかの形のリテラルはエラーになる（`lib/DecimalConstantWhereNoTypeReaches.ml`）。Decimal どうしの `*` は、`TDecimalProduct` の節になる（`lib/ProductOfDecimals.ml`）。

  `Zustral.Decimal` の `divide` と `multiply` と、その `checked` の形は、普通の呼び出しの規則を通らない（`augment_rounded_operation`、issue #78、#63）。結果の型は、位置に届いた型から決まる。2つの被演算子には、位置の型が届かない。型の付いた呼び出しは、このモジュールの本体にある `divideOrStop`、`divideOrNone`、`multiplyOrStop`、`multiplyOrNone` のどれかの呼び出しになる（`lib/RoundedOperationOnDecimals.ml`）。元の宣言の本体は、実行されない。被演算子の中の整数の `/` は、`lib/IntegerDivisionInOperand.ml` が探す。

呼び出しの型は、宣言された戻り値の型に、束縛を当てはめたものである（`handle_return_type_polymorphism`）。戻り値の型に、どの引数の型にも出ない型引数があるときは、呼び出しの位置が、その型引数を決める。位置の求める型を、宣言された戻り値の型の全体と照らすので、位置は、引数が束縛した型引数にも型を与える。その型が、引数の与えた型と違えば、型が合わないというエラーである。束縛は、宣言された戻り値の型に、1回だけ当てはめる。当てはめて入ってきた型の中の型引数は、囲んでいる宣言のもので、置き換えない。自分を呼ぶ呼び出しでは、その型引数が、束縛を持つ型引数と同じ名前を持つ。

仮引数の宣言の型は、型引数を含まないとき、引数へ届く（`infer_argument_with_declared_type`、issue #75）。関数、メソッド、関数ポインタの引数と、構成子の欄が、同じ規則に従う。呼び出しに求められる型があるかどうかは、関係ない。`price` が `Decimal[7, 2]` と宣言されていれば、`show(1.5)` の `1.5` は `Decimal[7, 2]` の定数になる。`Int64` と宣言された引数に書いた `if c then 1 else 2` の枝は、`Int64` になる。

位置の求める型も、引数へ届く（`augment_arglist_with_expected`、issue #55）。引数に型を付ける前に、宣言された戻り値の型を、位置の求める型と照らす。型引数を含む仮引数は、そのすべてがこの照合で決まるときだけ、型を引数へ届ける（`lib/TypesOfParametersFixedByPlaceOfCall.ml`）。`let o: Option[Int64] := Some(value => 5);` の `5` は、`Int64` になる。届いた型と違う型の引数が1つでもあれば、すべての引数に、位置の型を届けずに型を付け直す。そのときは、引数が型引数を決める。書き込みの参照を渡す `let r: &[Int32, R] := same(w);` が、この形である。位置の決める `T` は読み取りの参照で、引数の決める `T` は書き込みの参照だが、`let` は、書き込みの参照を読み取りの参照に変えるので、通る。

数値リテラルだけに当てはまる規則は、`lib/LiteralTyping.ml` にある。ただし、Decimal の型が届いたリテラルは、`infer_with_expected` が、その型の定数に変える（`lib/DecimalConstantOfLiteral.ml`、issue #74）。

整数リテラルは、自分の型を持たない。型が届く位置では、届いた型になり、その型に収まらなければエラーである。型の届かない位置では、既定の型 `Int32` になり、`Int32` に収まらなければエラーである（issue #155）。型の届かない位置とは、呼び出しの位置が決めない型引数に束縛される引数（`printLn(5)`）、リテラルどうしの比較、`@embed` の引数などである。`if` 式に届いた型は、2つの枝に届く（`infer_with_expected`、issue #35）。`let x: Int64 := if c then 1 else 2;` の `1` と `2` は `Int64` になる。片方の枝の型が、もう片方へ届くことはない。条件には届かない。型の届かない `if` 式（`printLn(if c then 1 else 2)`）の枝は、型の届かない位置である。スパンの添字（`s[i]`）は、型が届く位置である。添字は `Index` でなければならず、`check` で `Index` と照らす（issue #158）。リテラルの添字は `Index` になる。ほかの整数型の変数は、添字にできない。枝がリテラルの `if` 式（`s[if b then 0 else 1]`）は、枝のリテラルが `Index` になるので、添字にできる。`infer` は、型の届かない位置の式に使う。整数リテラルを、ここで既定の型に照らす。引数、演算子の片方だけのリテラル、`check` と `check_annotated` に渡した式は、後で位置の型と照らす。位置の型が整数型でないとき、`expect_value_of_type` は、型が合わないというエラーにする。`match_type_with_value` は、型引数をリテラルの既定の型に束縛するので、リテラルを既定の型に照らす。

## 線形性の検査

```ocaml
type check_linearity = Tast.typed_module -> LinearityCheck.checked_module Outcome.t
```

`lib/LinearityCheck.ml` の `check_module_linearity` が、線形の値がちょうど1回使われることと、借用の規則を調べる。関数とメソッドの本体を、1つずつ、実行の順にたどる。

たどりながら、状態の表を持つ。表は、変数ごとに、型と、使用の状態（`var_state`）を持つ。状態は `Unconsumed`、`BorrowedRead`、`BorrowedWrite`、`Consumed` の4つである。

規則は、次のとおりである。表には、宇宙を問わず、すべての変数が入る。`Consumed` になり、エラーが出るのは、宇宙が `Linear` か `Type` の変数だけである。例外は、書き込みで借用されている変数を読むエラー（規則 2）、`borrow` 文のエラー（規則 5）、借用されている変数への代入のエラー（規則 8）で、どの宇宙の変数にも出る。

1. 引数を、`Unconsumed` で表に入れる。`let` や `case` の束縛も、同じに入れる。`for` のループの変数も、本体をたどる間、同じに入れる（issue #191）。式が使う変数が表になければ、コンパイラの内部エラーである（issue #247）。
2. 式を調べるとき、表の変数ごとに、式の中で使われた回数を数える。`if` 式は、2つの枝のどちらかだけを評価するので、枝の回数は足さない。2つの枝で回数が同じなら、その回数を数える。片方の枝だけが使えば、エラーである。`and` と `or` の右辺は、左辺で結果が決まると評価しない。右辺が使えば、エラーである。書き込みの参照と書き込みのスパンは、使わずに捨ててよいので、片方の枝や右辺だけで使える。そのときは、使ったものとして扱う。式の後でもう一度使うと、エラーである。`Unconsumed` の変数を1回使うと、`Consumed` になる。2回以上使うとエラーである。借用されている変数や、もう使った変数を使うのもエラーである。関数ポインタの変数の呼び出し `f(1)` は、その変数を1回使う（issue #216）。書き込みで借用されている変数は、宇宙が `Free` でも、読めない（issue #179）。`if` 式の片方の枝や、`and` と `or` の右辺だけが読むときも、同じである。参照を通して変数が変わりうるので、読んだ値が、評価の順で変わるからである。`show(x, bump(&!x))` は、`x` を読む引数と、`x` を書き込みで借用する引数が同じ文にあるので、エラーである。制御の持ち上げが別の文へ分ける式にも、同じ規則が及ぶ。`for` では下限と上限の間、代入では右辺と、左辺の添字の式の間である。これは、持ち上げの前に、脱糖が調べる（「脱糖」の節、issue #192）。読み取りで借用されている `Free` の変数は、読める。制御の持ち上げが一時変数へ移した式（`for` の下限と上限、代入の右辺）は、元の文の被演算子である。先に評価する式だけを包む借用は、その一時変数の文で終わっている。後に評価する式（`for` の上限、代入の左辺の添字）が使う変数は、その借用が続いているものとして、もう一度確かめる（issue #217）。`for i from r->n to bump(r)` と `sp[bump(r)] := r->n` は、`show(r->n, bump(r))` と同じエラーになる。
3. ループの本体は、0 回も、何回も回る。本体をたどる前と後で、変数の状態が同じでなければならない。本体で使って代入し直していない変数も、ループの前に使ってあって本体で代入したままの変数も、エラーである。宇宙が `Linear` か `Type` の変数だけを比べる。
4. `if` は、2つの枝を別々にたどり、両方の表にある変数の状態が同じことを確かめる。宇宙が `Linear` か `Type` の変数だけを比べる。`case` は、すべての枝の表を、1つの枝の表と比べる。どの枝の後でも、変数の状態は同じになる。
5. `borrow` 文は、元の変数が `Unconsumed` であること（読み取りの借用なら、`BorrowedRead` でもよい）を確かめ、本体をたどる間、`BorrowedRead` か `BorrowedWrite` にする。本体の後で、借用の前の状態に戻す。読み取りの借用は、読み取りの借用の中でも行える。そのとき、元の変数は借用の前から `BorrowedRead` なので、内側の借用が終わっても `BorrowedRead` のままである。
6. `return` 文では、表のすべての変数が `Consumed` でなければならない。書き込みの参照と書き込みのスパンは、使わずに捨ててよい。
7. 束縛の範囲を出るとき、その変数が `Consumed` でなければエラーである。書き込みの参照と書き込みのスパンは除く。
8. 使った変数に代入すると、`Unconsumed` に戻る。使っていない変数への代入はエラーである。借用されている変数への代入は、どの宇宙の変数でもエラーである。

式の中で数えるのは、変数が使われた回数だけである。無名の借用（`&x`、`&!x`、借り直しの `&~x`）は、脱糖が `borrow` 文に書き換えている。

## 評価順の固定

```ocaml
type fix_evaluation_order = LinearityCheck.checked_module -> EvaluationOrderOfModule.ordered_module
```

Zustral は、1つの演算の被演算子を、書いた順に評価する（issue #53）。

- 算術の演算子と比較は、左辺、右辺の順に評価する。
- 呼び出しの引数は、呼び出しに書いた順に評価する。関数、メソッド、関数ポインタの呼び出し、レコードと union の構築、`@embed` で同じである。名前付きの引数も、仮引数や欄を宣言した順ではなく、書いた順に評価する。
- 添字の式（`a[i]`）は、添字を付ける値、添字の順に評価する。
- `and` と `or` は、左辺を評価し、それで結果が決まらないときだけ、右辺を評価する。`if` 式は、条件を評価し、選ばれた枝だけを評価する。
- 代入文は、右辺を評価してから、左辺のパスを評価する。制御の持ち上げが、右辺を一時変数に入れる文を、代入の前に置くからである。

生成する C では、1つの演算の被演算子が、1つの C の演算の被演算子になる。C は、関数の引数や演算子の両辺を、どの順に評価するかを決めていない。gcc は引数を後ろから評価し、clang は前から評価する。`lib/EvaluationOrderOfModule.ml` の `fix_evaluation_order_of_module` が、関数とメソッドの本体を、C の順が結果に出ない形に書き換える。

書き換えるのは、式である（`lib/EvaluationOrderOfExpression.ml`）。演算ごとに、被演算子を前から順に見る。その被演算子と、それより後ろのどれかの被演算子が、どちらも「評価の順で結果が変わりうる式」なら、その被演算子を一時変数に入れる文を作り、式を持つ文の前に置く（`lib/EvaluationOrderOfStatement.ml`）。式の中の元の位置には、一時変数を読む式を入れる。評価の順で結果が変わりうる式は、プログラムから見えることをする式である（`lib/EvaluationOrderDependence.ml`）。呼び出し、`@embed`、プログラムを止めることのある演算（添字、単項の `-`）がそうである。算術の演算子は、メソッドの呼び出しである。

それ以外の被演算子は、動かさない。変数、定数、リテラルがそうである。変数を読む被演算子の値は、間に評価される被演算子では変わらない。書き込みの借用が及んでいる変数の読み取りは、線形性の検査が断っているからである（issue #179）。評価の順で結果が変わりうる被演算子が1つしかない演算も、そのままである。こうした式から生成する C は、この段がないときと同じである。

`and` と `or` の右辺、`if` 式の枝は、片方の道でだけ評価される。その中の被演算子を一時変数に入れる文は、その道でだけ実行しなければならない。C の `&&`、`||`、`?:` の中には文を書けないので、式を `if` 文に書き換える。`if` 文の枝が、その文を実行し、式の値を一時変数に代入する。

一時変数の名前は、`_evaluated_in_order_` に番号を付けたものである。番号は、関数ごとに 0 から振る。型は、型検査が式に付けた型である（`TastUtil.get_type`）。

この段を、線形性の検査の後、本体の取り出しの前に置く理由は、3つある。

- 型検査と線形性の検査は、書いたままの式を見る。エラーの文面と位置は、この段があっても変わらない。一時変数が線形の値や参照を持っても、検査はもう済んでいる。
- 無名の借用は、脱糖が、文を包む `borrow` 文に書き換えている。この段が作る文は、その `borrow` 文の中に入る。脱糖より前に被演算子を別の文に分けると、文ごとに別の `borrow` 文になり、前の被演算子の借用が、後ろの被演算子の前に終わる。読み取りの参照を持ったまま、同じ変数を書き込みで借用できてしまう。制御の持ち上げは、`for` の下限と上限と、代入の右辺を、この形で別の文に分ける。そこで起きる重なりのうち、片方が `&!x` か `&~x` で借用するものは、脱糖が、持ち上げの前に断る（issue #192）。
- 汎用の関数の本体は、環境に入る前に書き換わる。どの単相も、書き換えた後の本体から作られる。

呼び出しの節（`TFuncall`、`TMethodCall`、`TVarMethodCall`）は、引数を仮引数の順に持つ。名前付きの引数を書いた順は、型検査が、節の `written_argument_order` に残す。レコードと union の構築の節は、引数を書いた順に持つ。C の構造体の初期化は、欄を名指しするので、順を問わない。

この段が書き換えないものがある。

- 定数の値。C のマクロになるので、前に文を置けない。
- `@embed` の C の文字列。一時変数に入れなかった引数は、文字列の `$N` の位置に、式のまま入る。その式を、いつ、何回評価するかは、書いた C が決める。

## 本体の取り出し

```ocaml
type extract_bodies = env -> EvaluationOrderOfModule.ordered_module -> env Outcome.t
```

`lib/BodyExtractionPass.ml` の `extract_bodies` が、関数とインスタンスのメソッドの本体を、環境に入れる。汎用の関数を単相化するときに、本体が要るからである。失敗は、環境の内部エラーだけである。

## 単相化

```ocaml
type monomorphize = env -> EvaluationOrderOfModule.ordered_module -> (env * Mtast.mono_module) Outcome.t
```

`lib/Monomorphize.ml` の `monomorphize` が、汎用の宣言を、使われている型ごとの宣言に展開する。出力は `Mtast` である。単相は環境に登録する。単相の本体の中で、さらに別の単相が見つかれば、それも登録する。新しい単相がなくなるまで繰り返す。汎用の本体の型変数は、型引数の型で置き換える。型引数が名前のある型なら、名前のある型をそのまま入れる。置き換えた後の木は、汎用でないソースを型検査した木と同じ形である。単相化の後の型（`MonoType.mono_ty`）には、型変数が残らない。領域は、実行時の値を持たないので、どれも `Static` になる。関数とメソッドの単相の領域の型引数も、レコードと union の単相の領域の型引数も、借用の領域も同じである。そのため、`Tag[Rho]` と `Tag[Static]` は1つの単相になり、領域の型引数を取る関数に、借用の領域のレコードを渡せる（issue #142）。

## C の生成

```ocaml
type generate = env -> Supply.t -> Mtast.mono_module -> (c_unit * Supply.t) Outcome.t
```

`lib/CodeGen.ml` の `gen_module` が、`Mtast` のモジュールから、C の構文木（`lib/CRepr.ml`）の1つの単位を作る。C の変数の番号を、番号の元から取る。この段のコードは、例外を投げる箇所を持たない。型は `Outcome.t` のままである。中で呼ぶ環境の検索が、内部エラーを出しうるためである。

失敗するとプログラムを止める演算は、ソースの位置を文面に出す（issue #58）。

- **木の節。** `Ast` から `Mtast` までの、呼び出し、算術の演算、符号の反転、添字の節が、`span` を持つ。算術の演算の `span` は演算子のもの、添字の `span` は経路の全体のものである。型検査が、算術の演算とメソッドの名前の呼び出しを、`span` を持つメソッドの呼び出しの節にする。
- **C の引数。** `gen_position` が、`span` のファイルの名前と始まりの行を、`Interest.zum:42` の形の C の文字列にする。C の関数は、それを最後の引数で受け取る。受け取るのは、`lib/prelude.c` の `au_negate_*` と `au_array_index`、組み込みの数の型の止まるメソッド、Decimal の `au_decimal_add_or_stop` と `au_decimal_subtract_or_stop` である。`divide` と `multiply` では、コード生成ではなく型検査が、位置を文字列の定数の引数にして `divideOrStop` と `multiplyOrStop` へ渡す（`lib/RoundedOperationOnDecimals.ml`、issue #78、#63）。位置の形は、どちらも `Span.file_and_line` が決める。どのメソッドが止まるかは、`lib/BuiltInMethodThatStopsProgram.ml` が答える。
- **文面。** 止まるときだけ、`lib/prelude.c` の `au_abort_at` が、文面と位置を並べて出す。

## 仕上げ

```ocaml
type finish = env -> c_unit list -> entrypoint option -> c_program Outcome.t
```

すべてのモジュールの後に、`lib/Compiler.ml` の `finish` が1回だけ動く。

1. 公開する関数を単相化する（`Monomorphize.monomorphize_wrappers`）。その C を、1つの単位として作る。
2. 公開する関数の包みを作る（`lib/ExportInstantiation.ml` の `all_wrappers`）。
3. エントリポイントが与えられていれば、その C を作る（`lib/Entrypoint.ml` の `entrypoint_code`）。

出力の `c_program` は、C の前置き（対応する環境の検査 `lib/check-that-the-c-compiler-and-target-are-supported.h`、`lib/prelude.c`、Decimal を出力する `lib/print-the-canonical-text-of-a-decimal.h`）、モジュールごとの単位、公開する関数の単相の単位、包みの単位、エントリポイントを、書き出す順に持つ。

## 文字列にする

C のプログラムを文字列にするのは、端である。`cli/CliEngine.ml` が、`lib/CRenderer.ml` の `render_program` を1回だけ呼ぶ。端は、その文字列をファイルに書き、実行ファイルを作るときは `cc` を呼ぶ。
