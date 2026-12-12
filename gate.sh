#!/bin/sh
# "May land": every check here passes, or nothing lands (factorium runs it on
# every landing).
set -eu
cd "$(dirname "$0")"
start=$(date +%s)
# The toolchain MoonBit's default channel offers now: scripts/moon-path
# finds or installs it, and fails unless it prints exactly the pair the
# channel names. Every step below runs on that one pair, named first.
. scripts/moon-path
echo "gate: $TIDE_CLI_MOON, moonc $TIDE_CLI_MOONC" >&2

moon fmt --check
moon check --deny-warn --target native
# Alone, before the tests: beside them it shares the cores, and its time
# measures them (`tide-cli help gate`).
moon prove
# The tests, run by slimfit, which holds them to .slimfit/baseline.json
# (`slimfit help factorium`).
slimfit check
# What the cut releases, built into a temporary directory (ADR 0006). First,
# as it renews a stale version stamp: the build after it then reuses
# cmd/main's, one release build per gate.
packaging/release.sh dry
moon build --target native --release
docfit check
truefit contract >/dev/null
echo "gate: green in $(( $(date +%s) - start ))s" >&2
