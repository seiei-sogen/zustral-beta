#!/usr/bin/env bash
# Observation of rows 2.2-#124, 4-#33, 1-#219 and 1-#44-decimal: what those defaults removed, or did not add, is not there.
# Arguments: the compiler. Run from the root of the repository.
zustral=$1
grep -rqF empty_args lib cli test && { echo "empty_args is back"; exit 1; }
for path in lib/HtmlError.ml test-programs/make.py test-programs/Makefile; do
  [[ ! -e $path ]] || { echo "$path is back"; exit 1; }
done
grep -qiE 'html|temporary' <<< "$("$zustral" compile --help)" && { echo "compile --help names an option for error.html or for the temporary files"; exit 1; }
grep -rqF Decimal standard/src && { echo "standard/src names Decimal"; exit 1; }
exit 0
