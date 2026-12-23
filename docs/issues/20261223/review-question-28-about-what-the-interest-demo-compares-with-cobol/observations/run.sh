#!/usr/bin/env bash
# Runs the programs of this directory and compares what they print with expected.txt.
#   run.sh            compare
#   run.sh --record   rewrite expected.txt
# Needs ./zustral (make) and nix. ZUSTRAL_NIXPKGS works as in docs/research/cobol-decimal-semantics/run.sh.
set -uo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd "$HERE/../../../../.." && pwd)
NIXPKGS=${ZUSTRAL_NIXPKGS:-github:NixOS/nixpkgs/$(python3 -c '
import json, sys
print(json.load(open(sys.argv[1]))["nodes"]["nixpkgs"]["locked"]["rev"])' "$ROOT/flake.lock")}
W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT

PACKAGES=$(nix build --no-link --print-out-paths "$NIXPKGS"#{gnu-cobol.bin,gnu-cobol.lib,gmp.dev}) || exit 2
COBOL_BIN=$(grep 'gnu-cobol.*-bin$' <<< "$PACKAGES") COBOL_LIB=$(grep 'gnu-cobol.*-lib$' <<< "$PACKAGES")
GMP_DEV=$(grep 'gmp.*-dev$' <<< "$PACKAGES")
export COB_CFLAGS="$("$COBOL_BIN/bin/cob-config" --cflags) -I$GMP_DEV/include"

cobol() { # name std [edit]: compiles the program in the fixed format, after an edit with sed, and runs it
  sed "${3:-}" "$HERE/$1.cob" > "$W/cobol.cob"
  "$COBOL_BIN/bin/cobc" -std="$2" -x "$W/cobol.cob" -o "$W/cobol" && LD_LIBRARY_PATH=$COBOL_LIB/lib "$W/cobol"
}

STDLIB=()
for m in Tuples Bounded Equality Order Box Buffer String StringBuilder IO/IO IO/Terminal; do
  STDLIB+=("$ROOT/standard/src/$m.zui,$ROOT/standard/src/$m.zum")
done
zustral() { # name entry-point output: compiles the program with the standard library, prints the description of an error
  (cd "$HERE" && "$ROOT/zustral" compile "${STDLIB[@]}" "$1.zum" --entrypoint="$1:$2" --output="$W/$3") 2>&1 |
    grep -A 1 'Description:' | sed -n '2s/^ *//p'
}

# 10,000 accounts with one to three balances, whose product fits in 11 digits, and what is right for each, in integers.
python3 - "$W" <<'PY'
import random, sys
random.seed(28)
with open(sys.argv[1] + "/normal.txt", "w") as balances, open(sys.argv[1] + "/exact.out", "w") as right:
    for number in range(10000):
        product, periods = 0, [random.randint(1, 61) for _ in range(random.randint(1, 3))]
        for days in periods:
            balance = random.randint(0, random.choice([99999999999 // sum(periods), 10 ** random.randint(1, 8)]))
            product += balance * days
            print(f"{number:05} {days:03} {balance:011}", file=balances)
        interest = product * 125 // (365 * 100000)
        national, local = interest * 15315 // 100000, interest * 5 // 100
        print(f"{number:05}", *(f"{n:011}" for n in (interest, national, local, interest - national - local)), file=right)
PY
printf '%s\n' '00001 182 00001000000' '00002 182 00999999999' '00003 182 00002000000' > "$W/overflow.txt"
sed 's/$/\r/' "$W/overflow.txt" > "$W/crlf.txt"
sed '1s/$/\n/' "$W/overflow.txt" > "$W/empty-line.txt"

observe() {
  zustral Interest main interest; zustral AccountsReadWithReadLine main accounts
  echo "== 10,000 accounts with $(wc -l < "$W/normal.txt") balances: the output of Interest.zum, byte for byte"
  "$W/interest" < "$W/normal.txt" > "$W/zustral.out"
  for std in default ibm; do cobol INTEREST "$std" < "$W/normal.txt" | cmp - "$W/zustral.out" && echo "as INTEREST.cob, -std=$std"; done
  cmp "$W/exact.out" "$W/zustral.out" && echo "as exact arithmetic, $(wc -l < "$W/zustral.out") records"
  echo "== an account whose product has 12 digits, between two others: account, interest, two taxes, paid"
  for std in default ibm; do echo "INTEREST.cob, -std=$std"; cobol INTEREST "$std" < "$W/overflow.txt"; echo "exit $?"; done
  echo "Interest.zum"; "$W/interest" < "$W/overflow.txt"; echo "exit $?"
  echo "== the most that the 14 digits of Interest.zum hold: 99,999,999,999 yen for 1,000 days, and then for 1,001"
  for days in 001 002; do printf '%s\n' '00001 999 99999999999' "00001 $days 99999999999" | "$W/interest"; echo "exit $?"; done
  echo "== every warning of GnuCOBOL about INTEREST.cob, but for a missing END-COMPUTE or END-DISPLAY"
  for std in default ibm; do
    echo "-std=$std"; (cd "$HERE" && "$COBOL_BIN/bin/cobc" -std=$std -Wall -Wextra -Wno-terminator -fsyntax-only INTEREST.cob); echo "exit $?"
  done
  echo "== that account, with ON SIZE ERROR on the product"
  for std in default ibm; do
    echo "INTEREST.cob, -std=$std: $(cobol INTEREST "$std" '/COMPUTE PRODUCT/a\               ON SIZE ERROR DISPLAY "SIZE ERROR " ACCOUNT END-COMPUTE' < "$W/overflow.txt" | grep SIZE)"
  done
  echo "== that account, with PRODUCT in a binary field (COMP)"
  for std in default ibm; do echo "INTEREST.cob, -std=$std: $(cobol INTEREST "$std" '/ PRODUCT /s/COMP-3/COMP/' < "$W/overflow.txt" | sed -n 2p)"; done
  echo "== the product in 11 digits, in Zustral"
  echo "ProductWithTheDigitsOfCobol.zum: $(zustral ProductWithTheDigitsOfCobol main refused)"
  for form in stopInExact stopInRound stopInAdding skipInExact skipInAdding dropHighDigits; do
    echo "OverflowInElevenDigits.zum, $form"; zustral OverflowInElevenDigits $form $form; "$W/$form"; echo "exit $?"
  done
  echo "== the place of the division"
  for std in default ibm; do cobol DIVISION-ORDER "$std" > "$W/division-$std.out"; done
  echo "formula, DIVISION-ORDER.cob -std=default, -std=ibm, the rule in the manuals of IBM"
  # The manuals: a quotient keeps as many decimals as the operand with the most decimals, here the 5 of the rate.
  python3 - <<'PY' | paste -d ' ' "$W/division-default.out" <(sed 's/.* //' "$W/division-ibm.out") -
for b, d, r in (10000000, 182, 125), (75478850, 139, 200):
    for interest in b * d * r // 365 // 10**5, b * r // 365 * d // 10**5, b * 10**5 // 365 * r * d // 10**10, b * d * (r // 365) // 10**5:
        print(f"{interest:011}")
PY
  echo "== three accounts in a file with CRLF, and with an empty line after the first"
  "$W/interest" < "$W/overflow.txt" > "$W/zustral.out"; cobol INTEREST default < "$W/overflow.txt" > "$W/cobol.out"
  for input in crlf empty-line; do
    echo "$input: $("$W/accounts" < "$W/$input.txt") read with readLine"
    echo "$input: change in the output of Interest.zum: $("$W/interest" < "$W/$input.txt" | diff "$W/zustral.out" - && echo none)"
    echo "$input: change in the output of INTEREST.cob: $(cobol INTEREST default < "$W/$input.txt" | diff "$W/cobol.out" - && echo none)"
  done
}

observe > "$W/observed.txt" 2>&1
if [[ ${1:-} == --record ]]; then cp "$W/observed.txt" "$HERE/expected.txt"; else diff -u "$HERE/expected.txt" "$W/observed.txt" && echo "match"; fi
