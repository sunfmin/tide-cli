# A tool's gate runs truefit check, and lists its tests from the sources

Up to skeleton 21 a tool's gate ran `truefit contract`, which judges only the stand-ins `truefit.toml` declares; the seed declared none and said nowhere where one goes, and across the host's repositories nine stand-ins went unjudged. Asked why truefit had not made it the default, the owner answered the recommendation, one `truefit check` that refuses an undeclared stand-in or an unchecked promise and the generators taking it by default, with "都按照你的推荐开票吧" (Felix, 2026-12-12, control-center session).

truefit's side of it is sunfmin/truefit's docs/adr/0004-truefit-check-is-the-gates-one-step-and-finds-stand-ins-by-default.md, agent-cli's sunfmin/agent-cli's docs/adr/0038-the-gate-runs-truefit-check-and-refuses-an-older-truefit.md.

So the skeleton's `gate.sh` runs `truefit check` in place of `truefit contract`, after refusing a `truefit --version` older than `@skeleton.TRUEFIT`, naming the upgrade; an older truefit is never run in an older step's place. `new` runs `truefit check` where it ran `truefit promise`. The seed `truefit.toml` names `tests/standins/` and `[contract] standins`. The rule `gate_step` asks for `truefit check`, read from a line's unquoted words, not its comments or messages. No workflow installs or runs the fits, so no CI pin moves.

MoonBit lists no test without running the suite, so the seed's `[promises] tests` is `scripts/test-names.sh`, tide-cli's own copied into each tool: it reads each `test "<name>"` from the sources git knows. The gate's `slimfit check` has run the tests by then. The seed's old line, `moon test -v 2>&1 | sed …`, ran the suite a second time, and its pipe turned a failing suite into a shorter list: the rule `tests` names a `truefit.toml` that still runs `moon test`, as `truefit.toml` is a seed `upgrade` leaves alone.

Measured 2026-12-12 under `factorium worker exclusive`: tide-cli's whole `moon test --target native -v` took 91 s at factorium's load 97 to 146 and listed 192 of 221 tests, 29 failing in a run that raced an edit, and `sed` exited 0; `scripts/test-names.sh` took 0.4 s and listed the 221, the same names; tide-cli's `truefit check` 1.1 s. A fresh `tide-cli new demo` gate was green in 20 s warm. Again: `time scripts/test-names.sh | wc -l`, `time truefit check`.

## Considered Options

- **Read slimfit's last test log**: right only where `slimfit check` ran on the same tree just before, never at idle.
- **Run `moon test -v` with the pipe made strict**: the suite twice a gate, past `tests_limit` on tide-cli.
- **Fall back to `truefit contract` on an older truefit**: one tree, green on one machine and red on another.
