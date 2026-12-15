#### 2026-12-15、コミット 85f21acd の木（git archive）に、variants-tried-before-the-plan/ の README の試作のパッチを当てた写しで実行した。Linux x86_64
#### 再実行: git archive HEAD | tar -x -C 写し、写しで git apply パッチ、写しで nix-shell --command 'tools/refactoring/run-every-ci-check-locally.sh'

ok    make (31s)
ok    make-test (8s)
ok    end-to-end (228s)
ok    command-line (3s)
ok    metrics-equal-the-record (12s)
ok    no-unused-exports (6s)
ok    every-message-has-a-test (0s)
ok    no-error-escapes-a-stage (2s)
ok    only-environment-makes-ids (0s)
ok    every-wording-is-shown (170s)
ok    every-line-is-executed (126s)
ok    examples (7s)
ok    stdlib-build (0s)
ok    stdlib-test (0s)
exit 0
