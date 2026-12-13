#!/bin/sh
# The slow gate (factorium.toml's `[gate] slow`), run at promotion before the
# base moves: what gate.sh leaves out, the tests of cmd/main/slow_wbtest.mbt,
# each marked `#skip` so no other run takes them (each tool they write gated
# whole), and `truefit model`.
set -eu
cd "$(dirname "$0")"
. scripts/moon-path
start=$(date +%s)
moon test --target native --include-skipped cmd/main/slow_wbtest.mbt
# The models truefit.toml declares, and their traces: minutes, guarding the
# base, so here and not in gate.sh (`tide-cli help gate`).
truefit model >/dev/null
echo "slow: green in $(( $(date +%s) - start ))s" >&2
