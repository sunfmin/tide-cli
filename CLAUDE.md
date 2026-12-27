# tide-cli

tide-cli adapts agent-cli's rules and generator to MoonBit tools for AI agents. See `docs/adr/` from ADR 0001.

- **Toolchain:** MoonBit's default channel's newest, resolved each run by `scripts/moon-path` (ADR 0021): every script that runs moon sources it first, and so does a shell you run moon in by hand (`. scripts/moon-path`). No file pins a version.
- One director coordinates work with `ringmaster` in one directory on one branch. Run focused tests and commit. The director runs `./gate.sh` and `./slow.sh` once and pushes the default branch when both pass. File leftover work as a GitHub issue.
- `tide-cli next --plan` prints the tasks of `next --all` for `ringmaster plan` and writes nothing to stdout when there are none.
- `./gate.sh` checks format, warnings and tests, then runs `sendoff check`, `packaging/release.sh dry`, the native release build, docfit, `truefit check` and `truefit model`. `slimfit check` runs the tests against `.slimfit/baseline.json`.
- `./slow.sh` runs the tests in `cmd/main/slow_wbtest.mbt`, marked `#skip` because each runs a generated tool's full gate.
- Only when the owner asks for a release, run `sendoff plan tide-cli`. Review the commits, versions, order and any refusals, then run `sendoff run <plan id>`.
- `truefit sim` runs `scripts/sim`. Seeded schedules and crashes exercise `postgres/` migrations in `sim/` and competing job runners in `jobs/sim_wbtest.mbt`. `truefit model` checks `models/Migrate.tla` and `models/Lease.tla` against their traces.
- **agent-cli is read, never changed here.** Its frozen manual stays pinned at `.agent-cli-rev`.

## MoonBit conventions

- A package is a directory with a `moon.pkg`; blackbox tests end `_test.mbt`, whitebox tests `_wbtest.mbt`.
- Code is in blocks separated by `///|`.
- Last step of a change: `moon info && moon fmt`, then read the `.mbti` diff: a change there is a change to what the package offers.
- `moon test --update` refreshes snapshots; prefer `assert_eq` for stable results.
