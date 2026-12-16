#!/bin/sh
# The slow gate (factorium.toml's `[gate] slow`), run at promotion before the
# base moves: what gate.sh leaves out, the tests of cmd/main/slow_wbtest.mbt,
# each marked `#skip` so no other run takes them (each tool they write gated
# whole), and `truefit model`.
set -eu
cd "$(dirname "$0")"
# The scratch directories in $TMPDIR whose maker ended are removed as this
# starts and as it ends, however it ends: a run its limit ends by a signal
# runs none of its tests' defers, and left theirs (3, on 2026-12-15).
scripts/scratch-left.sh sweep
trap 'scripts/scratch-left.sh sweep' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
. scripts/moon-path
start=$(date +%s)
moon test --target native --include-skipped cmd/main/slow_wbtest.mbt
# The models truefit.toml declares, and their traces: minutes, guarding the
# base, so here and not in gate.sh (`tide-cli help gate`).
truefit model >/dev/null
echo "slow: green in $(( $(date +%s) - start ))s" >&2
