pipeline.png: pipeline.dot
	dot -Tpng pipeline.dot -o pipeline.png

# `sorry`（証明のない定理）だけを見逃す。最後の `sorry` を証明したら、この行を消す。
# `make check-decimal-spec-in-lean IGNORE_REMAINING_SORRY=` は、`sorry` でも失敗し、残りを行番号で出す。
IGNORE_REMAINING_SORRY = -Dwarn.sorry=false

.PHONY: check-decimal-spec-in-lean
check-decimal-spec-in-lean:
	@cd ../spec/lean && lean --version | grep -qF "version $$(sed 's/.*:v//' lean-toolchain)," \
	  || { echo "PATH の lean が、spec/lean/lean-toolchain の版でない" >&2; exit 1; }
	cd ../spec/lean && lean -DwarningAsError=true $(IGNORE_REMAINING_SORRY) Decimal.lean
