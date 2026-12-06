#!/bin/sh
# "May land": every check here passes, or nothing lands (factorium runs it on
# every landing).
set -eu
cd "$(dirname "$0")"
start=$(date +%s)
PATH="$HOME/.moon/bin:$PATH"
export PATH

want=$(cat .moon-version)
have=$(moon version)
[ "$have" = "$want" ] || { echo "gate: moon is '$have', .moon-version pins '$want'" >&2; exit 1; }

moon fmt --check
moon check --deny-warn --target native
moon test --target native
moon build --target native --release
docfit check
truefit contract >/dev/null
echo "gate: green in $(( $(date +%s) - start ))s" >&2
