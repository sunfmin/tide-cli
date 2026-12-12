# Rust parts become MoonBit packages, proofs and core libraries

Each part of an agent-cli tool has a MoonBit form, on moon 0.1.20261126 (moonc v1.0.0-rc1, `.moon-version` then; what `moon prove` cannot read, below and in ADR 0007 and 0010, was checked again on 0.1.20261207, moonc v1.0.0-rc2, and still holds):

- **Pure crates** become pure packages, each with `"proof-enabled": true`, checked by `moon prove` (why3 with z3, cvc5 or alt-ergo).
- **The effect crate** becomes one package holding `handle(Request) -> Answer`; **the thin binary** is `cmd/main`.
- **clap and agent-help** become `moonbitlang/core/argparse` (in the toolchain's core) and tide-cli's own help library. MoonBit has no derive macros like clap's, so a command's help stays on its type through a trait each command type implements, its text the trait method written beside the type, and the enum of commands answers it by an exhaustive `match`: a command left out fails `moon check --deny-warn`.
- **serde_json** becomes `moonbitlang/core/json`. `#derive(ToJson)` writes an enum as `["Add",{"text":"hi","dry_run":false}]`, and its tagging options are deprecated (`Use a manual trait implementation instead`), so `Request` and `Answer` implement `ToJson` and `FromJson` by hand in agent-cli's shape (`{"command": "add", …}`), held by a round-trip test.
- **The `--version` stamped by build.rs** becomes a `pre-build` of the binary's package that writes the version from `moon.mod` and `git rev-parse` into a generated `.mbt` (a probe printed `0.1.0+gd9069b4`).

## What `moon prove` carries

It proves a function's `proof_require` and `proof_ensure` on integers, and loop invariants. It cannot carry two things Flux does:

- **A function without a contract is not checked**: a caller with none passing `-1` where `hi >= 0` is required was proved green; given a contract, the same call failed. So a pure package's public function carries a contract wherever `moon prove` can read its body, and `tide-cli doctor` names one that can but has none.
- **Lengths**: `proof_require: s.length() <= 10` and `a[0]` in a contracted body are refused (`unsupported primitive operator in logic body`). A bound on a text's or an array's length is a type whose only constructor checks it.

## Considered Options

- **`TheWaWaR/clap@0.3.0` or `mizchi/admiral@0.1.3`**: a third-party pin for what core's argparse does.
- **`PaiGack/moon_shadow@0.3.3`** for the version: a dependency for one line a pre-build writes.
