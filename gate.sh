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
# Each C stub as Windows' build of the release reads it, which no host
# here builds before a cut: a POSIX-only header or call outside an
# `#ifndef _WIN32` block fails here, named by file and line
# (scripts/posix-only.sh).
scripts/posix-only.sh
# Alone, before the tests: beside them it shares the cores, and its time
# measures them (`tide-cli help gate`).
moon prove
# Every scratch directory a test makes is gone after: one the tests leave
# (its maker ended) fails here, named (scripts/scratch-left.sh). They make
# them in a directory of this gate's own, so what a run beside it leaves,
# killed, is not counted.
# Those an earlier run left, ended by its limit before its tests' defers
# ran (3 of slow.sh's on 2026-12-15), are removed first, and this run's
# as it ends, however it ends.
scripts/scratch-left.sh sweep
TIDE_CLI_SCRATCH=$(scripts/scratch-left.sh run)
export TIDE_CLI_SCRATCH
# Every process this run starts, each inheriting that directory, is ended
# before it returns, however it ends: a test's helper that leaves the
# session factorium ends with the gate (setsid), or a build tool that puts
# its compilers in groups of their own, would write into the checkout after
# it is gone (scripts/procs-left.sh). By the trap, and by a watcher in a
# session of its own, which a gate ended by a signal leaves running 5 s: a
# SIGKILL runs no trap, and a limit's misses what starts meanwhile.
watcher=$(scripts/procs-left.sh watch "$TIDE_CLI_SCRATCH" $$)
trap 'ended=$?; [ "$ended" -ge 128 ] || kill "$watcher" 2>/dev/null; scripts/procs-left.sh end "$TIDE_CLI_SCRATCH" $$ "$watcher"; scripts/scratch-left.sh sweep "$TIDE_CLI_SCRATCH"' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
# The tests, run by slimfit, which holds them to .slimfit/baseline.json
# (`slimfit help factorium`). Bounded: moon bounds no test, and a run that
# takes 15-140 s at the host's usual load (its build included) is ended at
# 300 s, red, naming the tests still running and what they wait on, never
# left silent until the landing's limit (scripts/bound.sh).
scripts/bound.sh 300 slimfit check
scripts/scratch-left.sh check
# What the cut releases, built into a temporary directory (ADR 0006). First,
# as it renews a stale version stamp: the build after it then reuses
# cmd/main's, one release build per gate.
packaging/release.sh dry
moon build --target native --release
docfit check
# Every tie truefit judges without the real system, in one run (`truefit
# check --help`): each promise of the ADRs checked by its test, listed by
# scripts/test-names.sh, and any stand-in under tests/standins/ declared.
# The simulations and models are slow.sh's; real runs `truefit next`'s.
truefit check
echo "gate: green in $(( $(date +%s) - start ))s" >&2
