# The language-independent rules move to a home both read

A rule such as the output contract holds for a MoonBit tool as for a Rust one (ADR 0002), so it needs one home that both agent-cli and tide-cli read.

Today no topic's file is free of Rust: of agent-cli's topic files (its crate agent-cli-rules, at commit f5f111f), only beliefs and words name none of cargo, crate, Flux, clap, serde or Rust. The output topic names "an enum in a pure crate", the gate topic names cargo fmt and verify.sh. Read as they are, they would tell a MoonBit tool's reader to run cargo.

So agent-cli splits each topic: its language-independent rules in a file of their own, which agent-cli's manual still includes, and its Rust form in another. tide-cli reads those files at the agent-cli commit it pins, from agent-cli's public repository, and embeds them in its manual when it is built (moon's `:embed` pre-build). A test fails when the embedded text differs from the pinned commit's, and `tide-cli doctor` names a newer agent-cli commit as drift. tide-cli's adapted topics hold only their MoonBit form.

Until agent-cli has split a topic, tide-cli reads it whole only if it names no Rust; for the rest, tide-cli's manual holds the MoonBit form alone. The split is an issue on the `agent-cli` checkout; agent-cli is not changed from here.

## Considered Options

- **(a) Read agent-cli's topics as they are, at a pinned commit**: one home, but a MoonBit reader gets Rust commands; it works for two topics today.
- **(c) tide-cli keeps its own copy**: a copy kept by hand drifts unseen.
