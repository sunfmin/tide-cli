# The language-independent rules move to a home both read

A rule such as the output contract holds for a MoonBit tool as for a Rust one (ADR 0002), so it needs one home that both agent-cli and tide-cli read.

Today no topic's file is free of Rust: of agent-cli's topic files (its crate agent-cli-rules, at commit f5f111f), only beliefs and words name none of cargo, crate, Flux, clap, serde or Rust. The output topic names "an enum in a pure crate", the gate topic names cargo fmt and verify.sh. Read as they are, they would tell a MoonBit tool's reader to run cargo.

So agent-cli splits each topic: its language-independent rules in a file of their own, which agent-cli's manual still includes, and its Rust form in another. tide-cli reads those files at the agent-cli commit it pins, from agent-cli's public repository, and embeds them in its manual when it is built (moon's `:embed` pre-build). A test fails when the embedded text differs from the pinned commit's, and `tide-cli doctor` names a newer agent-cli commit as drift. tide-cli's adapted topics hold only their MoonBit form.

agent-cli has split its topics (commit bff4a70): each one's common part is `help/common/<name>.md`, its Rust form `help/<name>.md`; `release` has no common part, `beliefs` and `words` are common only. A tide-cli topic is its parts, as agent-cli's is: the common part read at the pinned commit, then its MoonBit form, under `In MoonBit`. A link to a topic tide-cli names otherwise (`crates`, `flux`) is led to tide-cli's name (`packages`, `prove`), and a test fails when a MoonBit form holds a line of its common part.

Six topics stay tide-cli's own whole, because their common part states agent-cli's own design as a rule for every language:

- `packages` and `serve` say there is no async runtime, where tide-cli's runs on moonbitlang/async (ADR 0005), and add a one-line entry point and three builds.
- `prove`, `gate` and `checklist` hold Flux's verify script, its toolchain and a release of five platforms, where tide-cli proves with `moon prove` and is released as ADR 0006 says.
- `capabilities` holds the runtime a dependency pinned to a commit, never copied, where tide-cli copies it into the tool (ADR 0010).

The common parts tide-cli reads still name agent-cli's own commands, and those of `database` and `jobs` its synchronous runtime: their MoonBit form says what tide-cli does in their place. Moving those sentences into agent-cli's Rust parts, so the six can be read too, is an issue on the `agent-cli` checkout; agent-cli is not changed from here.

## Considered Options

- **(a) Read agent-cli's topics as they are, at a pinned commit**: one home, but a MoonBit reader gets Rust commands; it works for two topics today.
- **(c) tide-cli keeps its own copy**: a copy kept by hand drifts unseen.
