# Sourced first by the scripts that call clang. The version of a clang outside /nix/store/ is
# not pinned, and nix-shell leaves it in PATH when the argument that adds clang 16 is missing
# or misspelled (issue #68).
[[ $(command -v clang) == /nix/store/* ]] || {
  echo "clang is not the one of nix: [$(command -v clang)]. Run this in: nix-shell --arg withClang16ForChecksThatCompileCWithClang true" >&2
  exit 1
}
clang --version | head -n 1
