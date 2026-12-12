## In MoonBit

`gate.sh` first sources `scripts/moon-path`, which names the toolchain: MoonBit's default channel's newest, found or installed beside any other, and the gate fails unless it prints exactly the pair the channel names ([release](help:release) under the toolchain). The gate prints that pair, and every step runs on it. Then, all for the native target: `moon fmt --check`, `moon check --deny-warn`, `moon prove`, `slimfit check` in place of `moon test`, `packaging/release.sh dry`, the build the tool's `[cut]` releases ([release](help:release)), then `moon build --release`, reusing its binary; then `docfit check` and `truefit contract`.

- `factorium.toml` names what runs when: `[gate] fast` is `./gate.sh`; `[idle] tasks` is each fit's `next --all` and `tide-cli next --all`, after their `--version` lines. factorium's daemon has no moon on its `PATH`, so `tasks` starts with `. scripts/moon-path`, as `gate.sh` does. Both files' current text: `tide-cli new`, into a scratch directory (`tide-cli upgrade --help`).
- The last step of a change, before the gate: `moon info && moon fmt`, then read the `.mbti` diff.
