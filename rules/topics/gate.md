One `gate.sh` is the definition of "may land", the same wherever it runs.

It runs the moon at `$HOME/.moon/bin`, and fails unless `moon version` prints what `.moon-version` pins: moving the toolchain is a change of its own. Then, all for the native target: `moon fmt --check`, `moon check --deny-warn`, `moon prove`, the tests, run by `slimfit check` in place of `moon test`, `packaging/release.sh dry`, the build the tool's `[cut]` releases ([release](help:release)), then `moon build --release`, reusing its binary; then the other fits: `docfit check` and `truefit contract`. It trusts nobody's `PATH` but the toolchain's.

- `moon prove` runs alone, before the tests: beside them it shares the cores, and its time measures them.
- `factorium.toml` names what runs when: `[gate] fast` is `./gate.sh`; `[idle] tasks` is each fit's `next --all` and `tide-cli next --all`, after their `--version` lines. factorium's daemon has no moon on its `PATH`, so `tasks` starts with `. scripts/moon-path`, as `gate.sh` does. Both files' current text: `tide-cli new`, into a scratch directory (`tide-cli upgrade --help`).
- The last step of a change, before the gate: `moon info && moon fmt`, then read the `.mbti` diff.
