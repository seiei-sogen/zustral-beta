#!/usr/bin/env bash
# Observation of row 2.2-#42: the script that fetches nixpkgs with git is there, shell.nix reads
# what it fetches, and the inputs of the flake are as they were.
# Run from the root of the repository.
[[ -x tools/coding-agent-setup/fetch-pinned-nixpkgs-with-git.sh ]] || { echo "the script is not there"; exit 1; }
grep -qF nixpkgsCheckoutMadeWithGit shell.nix || { echo "shell.nix does not read the checkout"; exit 1; }
grep -qF 'github:NixOS/nixpkgs/nixos-23.05' flake.nix || { echo "the inputs of the flake changed"; exit 1; }
exit 0
