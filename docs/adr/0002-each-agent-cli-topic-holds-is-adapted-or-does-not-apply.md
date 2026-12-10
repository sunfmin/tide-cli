# Each agent-cli topic holds, is adapted, or does not apply

agent-cli's rules are its topics (`agent-cli help`, agent-cli 0.1.32). For MoonBit each one holds as it is (the rule unchanged, whatever language its words name), is adapted (the rule kept, its form MoonBit's), or does not apply yet.

| topic | here |
|---|---|
| beliefs | holds |
| crates | adapted: packages, ADR 0004 |
| flux | adapted: `moon prove` and checked types, ADR 0004 |
| output | holds |
| compose | holds |
| manual | adapted: tide-cli's help library, ADR 0004 |
| state | holds |
| handle | adapted: hand-written JSON, ADR 0004 |
| capabilities | holds: a tool chooses them |
| database, serve, jobs, streams | adapted, ADR 0005 |
| sessions, operators, support | adapted and deferred, ADR 0005 |
| alignment | holds |
| every-tool | adapted: the version stamped by a pre-build, ADR 0004 |
| tests | adapted: `moon test`, the real binary against stand-ins |
| diagnose | holds |
| gate | adapted: below |
| hand-in | adapted: the checks on the gate's moon, no lock file |
| release | adapted: `packaging/release.sh`, macOS arm64 through the tap (ADR 0006), Linux and Windows as the tool's GitHub release (ADR 0018) |
| words | holds |
| checklist | adapted: its items follow the rows above |

## The gate

A tool's one `gate.sh` stays "may land": `moon fmt --check`, `moon check --deny-warn`, `moon prove`, the tests under `slimfit check` in place of `moon test`, and a release build, for native, then `docfit check` and `truefit contract`.

## Rules held as types

Each rule agent-cli holds as a type has a MoonBit form, so nothing here meets ADR 0001's stop:

- A table is an enum, and a variant left out of a `match` fails `moon check --deny-warn` (`Error Warning (partial_match): Partial match, some hints: NotFound`, moon 0.1.20261126).
- A bound is a type whose only constructor checks it: a struct whose fields are private to its package.
- A bound or an order on integers is a contract `moon prove` proves (ADR 0004).

## Considered Options

- **Topics only some tools need dropped**: a capability is chosen per tool, so its topic stays.
