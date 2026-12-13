# tide-cli

agent-cli's MoonBit version: the rules and the generator for command-line tools written in MoonBit, read first by an AI agent. What it holds and the order it is built in: `docs/adr/`, from ADR 0001.

- **Toolchain:** MoonBit's default channel's newest, resolved each run by `scripts/moon-path` (ADR 0021): every script that runs moon sources it first, and so does a shell you run moon in by hand (`. scripts/moon-path`). No file pins a version.
- **`./gate.sh` is "may land".** Format, check with warnings denied, tests and a release build, all for native, then docfit and truefit.
- **`./slow.sh` is the slow gate, run at promotion:** the tests of `cmd/main/slow_wbtest.mbt`, each writing a tool and running its gate whole, marked `#skip` so gate.sh's run leaves them out, and `truefit model`.
- **The tests run under slimfit:** the gate runs `slimfit check` in place of `moon test`, held to `.slimfit/baseline.json`. Mutants run at promotion, picked by a second agent, none at a landing (`mutants_target`, `slimfit help factorium`).
- **What runs at once is simulated and modelled:** `sim/` runs `postgres/`'s own `migrate` against a stand-in store, and `jobs/sim_wbtest.mbt` two runners on one job against a store whose leases it ages, the order of their steps and their crashes chosen from a seed (`scripts/sim`, run by `truefit sim`); `models/Migrate.tla` and `models/Lease.tla` are their designs, checked by `truefit model`, the simulations' runs their traces.
- **agent-cli is read, never changed here.** A change it needs is an issue on the `agent-cli` checkout.

## MoonBit conventions

- A package is a directory with a `moon.pkg`; blackbox tests end `_test.mbt`, whitebox tests `_wbtest.mbt`.
- Code is in blocks separated by `///|`.
- Last step of a change: `moon info && moon fmt`, then read the `.mbti` diff: a change there is a change to what the package offers.
- `moon test --update` refreshes snapshots; prefer `assert_eq` for stable results.
