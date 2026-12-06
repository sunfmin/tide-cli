# tide-cli

agent-cli's MoonBit version: the rules and the generator for command-line tools written in MoonBit, read first by an AI agent. What it holds and the order it is built in: `docs/adr/`, from ADR 0001.

- **Toolchain:** the gate runs the moon at `$HOME/.moon/bin` and fails unless `moon version` prints what `.moon-version` holds. Moving the toolchain is a change of its own: update `.moon-version` in the same commit that makes the code pass on the new version.
- **`./gate.sh` is "may land".** Format, check with warnings denied, tests and a release build, all for native, then docfit and truefit.
- **The tests run under slimfit:** the gate runs `slimfit check` in place of `moon test`, held to `.slimfit/baseline.json`. MoonBit has no mutation tool, so no mutants run.
- **agent-cli is read, never changed here.** A change it needs is an issue on the `agent-cli` checkout.

## MoonBit conventions

- A package is a directory with a `moon.pkg`; blackbox tests end `_test.mbt`, whitebox tests `_wbtest.mbt`.
- Code is in blocks separated by `///|`.
- Last step of a change: `moon info && moon fmt`, then read the `.mbti` diff: a change there is a change to what the package offers.
- `moon test --update` refreshes snapshots; prefer `assert_eq` for stable results.
