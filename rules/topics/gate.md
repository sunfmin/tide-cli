One `gate.sh` is the definition of "may land", the same wherever it runs.

It runs the moon at `$HOME/.moon/bin`, and fails unless `moon version` prints what `.moon-version` pins: moving the toolchain is a change of its own. Then, all for the native target: `moon fmt --check`, `moon check --deny-warn`, `moon prove`, the tests, run by `slimfit check` in place of `moon test`, `packaging/release.sh dry`, the build the tool's `[cut]` releases (the script's header says each mode), then a release build of every package, `moon build --release`, which reuses the binary `dry` built; then the other fits: `docfit check` and `truefit contract`. It trusts nobody's `PATH` but the toolchain's.

- `moon prove` runs alone, before the tests: beside them it shares the cores, and its time measures them.
- The last step of a change, before the gate: `moon info && moon fmt`, then read the `.mbti` diff.
