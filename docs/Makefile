pipeline.png: pipeline.dot
	dot -Tpng pipeline.dot -o pipeline.png

.PHONY: check-decimal-spec-in-lean
check-decimal-spec-in-lean:
	@cd ../spec/lean && lean --version | grep -qF "version $$(sed 's/.*:v//' lean-toolchain)," \
	  || { echo "PATH の lean が、spec/lean/lean-toolchain の版でない" >&2; exit 1; }
	cd ../spec/lean && lean -DwarningAsError=true Decimal.lean
