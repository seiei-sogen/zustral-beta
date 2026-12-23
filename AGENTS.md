# AGENTS.md

コーディングエージェント向けの、このリポジトリでの作業指示。

## プロジェクト

Zustral は Austral のフォークで、業務バッチ処理と10進計算に特化したプログラミング言語である。
コンセプトは `README.md` にある。コンパイラは OCaml で書かれていて、実行ファイル名は `zustral` である。

## ビルドとテスト

ツールチェーンは Nix で揃える。コマンドは `nix-shell --command '...'` の中で実行する。
Claude Code のクラウド環境では、先に `tools/coding-agent-setup/fetch-pinned-nixpkgs-with-git.sh` を1回実行する。nixpkgs の tarball を取得できないので、同じタグを git で取得する（issue #42）。

- ビルド: `make`
- OCaml の単体テスト（`test/`）: `make test`
- end-to-end テスト（`test-programs/suites`）: `python test-programs/runner.py`
- end-to-end テストを clang で: `nix-shell --arg withClang16ForChecksThatCompileCWithClang true --command 'test-programs/run-the-end-to-end-suite-with-the-clang-16-of-nix.sh'`。runner.py は、C コンパイラを環境変数 `CC` から読む。既定は `gcc` である。
- コマンドラインのテスト: `python test-programs/cli-runner.py`
- Decimal の実行時の突き合わせ: `python test-decimal-runtime/compare-with-exact-arithmetic/compare-every-operation-and-its-mutants.py`
- `docs/decimal.md` の14節のどの行にもテストがあること: `python docs/check-that-every-compile-error-of-decimal-has-a-test.py`。計算で決まる表が正しいこと: `python docs/check-decimal-tables.py`
- 例と標準ライブラリまで含めた一通りの確認: `./run-tests.sh`

CI（`.github/workflows/build-and-test.yml`）は、これ以外にも `tools/refactoring/` のスクリプトで次を検査する。手元でも同じスクリプトを実行できる。

- 計測値が記録と一致すること（`measure.sh`）。値が変わるコミットでは `measure.sh --record` で記録し直す。
- エラーメッセージにはどれもテストがあること。
- コンパイラのどの行もテストで実行されること（`coverage.sh`）。

CI は、Decimal の実行時も `test-decimal-runtime/` のスクリプトで検査する。突き合わせは、gcc と clang 16 の両方で走らせる。clang を使う検査は、`nix-shell --arg withClang16ForChecksThatCompileCWithClang true --command '...'` の中で実行する。

## 配置

- `lib/`: コンパイラ本体。組み込みモジュールは `lib/builtin/`。`lib/BuiltInModules.ml` は `concat_builtins.py` が生成するので、手で編集しない。
- `lib/decimal-runtime/`: Decimal の実行時の C。生成する C に入れているのは、`print` が使うファイルだけである（`lib/print-the-canonical-text-of-a-decimal.h`）。ほかは、演算をコンパイラに足す issue（#76 から #81）が入れる。
- `cli/`, `bin/`: コマンドラインの入口。
- `standard/`: 標準ライブラリ。
- `test-decimal-runtime/`: Decimal の実行時の検査。`compare-with-exact-arithmetic/` が、Python の分数の計算との突き合わせである。演算の足し方は、そこの `README.md` にある。
- `docs/`: 仕様（`decimal.md` など）、計画、調査。
- `spec/lean/`: `docs/decimal.md` の算術の意味論を Lean 4 で形式化したもの。正本は `docs/decimal.md` である。検査は `make -C docs check-decimal-spec-in-lean` で実行する。`lean` は、Nix の環境には入っていない。
- `tools/coding-agent-setup/`: Claude Code のプラグインとスキルを入れるスクリプト。クラウド環境（Default と zustral）のセットアップスクリプトは、master にある `install-claude-code-plugins-and-skills.sh` を取得して実行する。そのため、このスクリプトへの変更は、master にマージしてから新しく作ったセッションに効く。Default では、ほかのリポジトリのセッションにも効く。
- `.claude/skills/cc-init-plugin-install/`: 上のスクリプトを実行するスキル。`/cc-init-plugin-install` で呼ぶ。
- `.claude/skills/zustral-software-factory/`: The Stral Software Factory。issue を2つの作業役に分けて並べ、1件ずつ PR にして、CI が通ったらマージまで回すスキル。調整役の手順が `SKILL.md`、作業役の手順が `worker-takes-each-assigned-issue-from-investigation-to-merge.md` である。`/zustral-software-factory` で呼ぶ。
- `docs/issues/`: The Stral Software Factory の作業記録。日付ごとのディレクトリに、調整役が書く issue の分け方（JSON）を置く。その下の issue ごとのディレクトリに、事前調査（JSON）と、修正計画（AsciiDoc）と、PR の木の計測値の合計（`totals.txt`）を置く。issue のない作業（README の項目を閉じる作業など）の記録は、何をするかを言う名前のディレクトリに置く。
- `.github/pull_request_template.md`, `.github/ISSUE_TEMPLATE/`: PR と issue のテンプレート。issue は「不具合」と「提案・判断」の2つである。PR のテンプレートは GitHub の画面から立てる PR にだけ効き、`gh api` で本文を渡す PR には効かない。

## 設計の考え方

設計は、Scott Wlaschin の "Domain Modeling Made Functional" の発想に従う。関数型のドメイン駆動設計である。

- コード例: https://github.com/swlaschin/DomainModelingMadeFunctional

## 命名

- そっけない名前を付けない。名前だけで、何が何をするのか、どこに属するのかが分かる、説明的な名前にする。
  - 主語・述語・目的語、または動詞・目的語の形にする。
  - あるいは、大項目・中項目・小項目の形にして、何に属するかが分かるようにする。
- 名前は、コードに手を入れるたびに見直して改善する。コーディングエージェントは既存の名前に引っ張られるので、分かりにくい名前を残すと、それが新しいコードにも広がるからである。

## ディレクトリ構造

- ディレクトリは、ドメイン単位で区切る。
- 一つのディレクトリに、ファイルを無造作に入れない。まずコードの論理構造を考え、その論理構造をそのまま写した形のディレクトリ構造にする。狙いは、大規模言語モデルがコードの意味を読み取りやすくすることである。
- ディレクトリ名も、上の「命名」に従う。
- ディレクトリ構造も、コードに手を入れるたびに見直して改善する。

## ファイルの分け方

- 一つのファイルに、関数をいくつも詰め込まない。これは AI がやりがちなことである。原則は、1ファイルに1関数である。
- 1ファイルは、原則として、コメントなどを除いて200行以内に収める。

## 書き方の約束

- Decimal まわりの用語は `CONTEXT.md` に従う。`_Avoid_` に挙がった言い換えは使わない。
- ドキュメント、コミットメッセージ、PR の説明は日本語で書く。
- 設計上の決定の経緯は GitHub Issues に残す（Decimal の地図は issue #9）。

## 作業の進め方

- 作業は、`/pstack:poteto-mode` で進める。
- テストは、`/superpowers:test-driven-development` に従って書く。
