#!/bin/sh
# The simulation of a job's lease (jobs/sim_wbtest.mbt) for one seed, as
# `truefit sim` runs it: its JSON lines, the verdict last.
set -eu
cd "$(dirname "$0")/.."
PATH="$HOME/.moon/bin:$PATH"
TIDE_CLI_SIM_SEED=$1 moon test --target native -p sunfmin/tide-cli/jobs \
    -f "the simulation of a job's lease*" 2>&1 | grep '^{'
