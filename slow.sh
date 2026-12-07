#!/bin/sh
# The slow gate (factorium.toml's `[gate] slow`), run at promotion before the
# base moves: what gate.sh leaves out, cmd/main's tests with each tool they
# write gated whole (`tool_gates_wanted` in cmd/main/upgrade_wbtest.mbt).
# At every landing those gates were 94% of cmd/main's CPU (measured
# 2026-12-07 with /usr/bin/time, each test alone: 612s of 652s).
set -eu
cd "$(dirname "$0")"
PATH="$HOME/.moon/bin:$PATH"
export PATH
start=$(date +%s)
TIDE_CLI_TOOL_GATES=1 moon test --target native -p sunfmin/tide-cli/cmd/main
echo "slow: green in $(( $(date +%s) - start ))s" >&2
