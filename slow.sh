#!/bin/sh
# The slow gate (factorium.toml's `[gate] slow`), run at promotion before the
# base moves: what gate.sh leaves out, cmd/main's tests with each tool they
# write gated whole (`tool_gates_wanted` in cmd/main/upgrade_wbtest.mbt), and
# `truefit model`.
# At every landing those gates were 94% of cmd/main's CPU (measured
# 2026-12-07 with /usr/bin/time, each test alone: 612s of 652s).
set -eu
cd "$(dirname "$0")"
. scripts/moon-path
start=$(date +%s)
TIDE_CLI_TOOL_GATES=1 moon test --target native -p sunfmin/tide-cli/cmd/main
# The models truefit.toml declares, and their traces: minutes, guarding the
# base, so here and not in gate.sh (`tide-cli help gate`).
truefit model >/dev/null
echo "slow: green in $(( $(date +%s) - start ))s" >&2
