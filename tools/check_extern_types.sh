#!/usr/bin/env bash
# Report every C symbol that is declared with two different signatures.
#
# One C symbol can only have one type, so a package that declares a symbol
# another package already declared has to agree on the types. The compiler
# rejects a second declaration that disagrees, which turns a mismatch into a
# build failure at the point where the two packages are loaded together.
#
# By default the walk covers the packages that are built together - the
# standard library, Kioto, Owl and the language server - because that is where
# a mismatch bites. `--all` walks every package in the tree, which also shows
# the mismatches between packages that never share a build.
#
# Usage: tools/check_extern_types.sh [--all] [root]

set -uo pipefail

ALL=0
if [ "${1:-}" = "--all" ]; then
    ALL=1
    shift
fi
ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

# name | normalized-signature
#
# The normalization drops the `lib` name and the parameter names: neither is
# part of the type. What is left is the parameter types and the return type.
normalize() {
    sed -E \
        -e 's/[[:space:]]+lib[[:space:]]+"[^"]*"//' \
        -e 's/[[:space:]]*:[[:space:]]*/:/g' \
        -e 's/[[:space:]]+//g' \
        -e 's/\(([a-zA-Z0-9_]+):/\(/g' \
        -e 's/,([a-zA-Z0-9_]+):/,/g'
}

sources() {
    if [ "$ALL" = "1" ]; then
        find "$ROOT" -type d \( -name bin -o -name .git -o -name docker-tests -o -name target \) -prune -o \
            -type f \( -name '*.mire' -o -name '*.mr' \) -print0 2>/dev/null
    else
        find "$ROOT/mire/src" "$ROOT/kioto/modules" "$ROOT/owl/src" "$ROOT/mireLSP/src" \
            -type f \( -name '*.mire' -o -name '*.mr' \) -print0 2>/dev/null
    fi
}

sources |
    xargs -0 grep -hE '^ *(pub )?extern fn ' 2>/dev/null |
    sed -E 's/^ *(pub )?extern fn ([a-zA-Z0-9_]+):(.*)$/\2|\3/' |
    while IFS='|' read -r name sig; do
        printf '%s|%s\n' "$name" "$(printf '%s' "$sig" | normalize)"
    done |
    sort -u |
    awk -F'|' '
        { if ($1 != prev) { prev = $1; seen = ""; count = 0 }
          if (index(seen, "[" $2 "]") == 0) {
            seen = seen "[" $2 "]"
            count++
            if (count == 1) first = $2
            else print $1 ":\n    " first "\n    " $2
          }
        }'
