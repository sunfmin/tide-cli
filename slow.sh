#!/bin/sh
# The director runs these slow checks alongside gate.sh before pushing
# the default branch. Each test in cmd/main/slow_wbtest.mbt runs the whole
# gate of a tool it writes, so #skip keeps it out of the regular suite.
set -eu
cd "$(dirname "$0")"
# The scratch directories whose maker ended are removed as this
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
echo "slow: green in $(( $(date +%s) - start ))s" >&2
