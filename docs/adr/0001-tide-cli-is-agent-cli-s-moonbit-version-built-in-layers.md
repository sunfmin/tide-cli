# tide-cli is agent-cli's MoonBit version, built in layers

Felix corrected the repo's first description (an agent that talks to a model) as a misreading: tide-cli is a second version of agent-cli, written in MoonBit, for command-line tools written in MoonBit. It does for a MoonBit tool what agent-cli does for a Rust one: the rules as its own help, a help library, `new`, `doctor` and `next`, `upgrade` and `add`, the runtime of the capabilities, and release. It is its own repository, not a MoonBit mode inside agent-cli, so agent-cli's Rust gate (Flux, cargo) stays apart from this one.

So the module is `sunfmin/tide-cli` and the binary names itself `tide-cli`. moon names an executable after its package directory (`cmd/main` builds `main.exe`; moon.pkg has no key to rename it), so the name `tide-cli` is given where the binary is installed.

What each part becomes is decided in its own record: the rules, topic by topic (ADR 0002); where the language-independent rules live (ADR 0003); each Rust part's MoonBit form (ADR 0004); the capabilities' runtime (ADR 0005); release (ADR 0006).

## The order of the layers

1. the help library and the output contract;
2. tide-cli's own manual and its generated skill;
3. `new`;
4. `doctor` and `next`;
5. `upgrade` and `add`;
6. each capability;
7. release.

A layer starts once the one before it has landed: each is built on what the one before gives.

## When to stop and ask Felix

Stop if a rule agent-cli holds as a type ("a rule is a type, not a habit") cannot be made a type or a proof in MoonBit, for a rule ADR 0002 marks as holding. File nothing and build nothing around it: escalate, naming the rule, what was tried and what MoonBit answered.

## Considered Options

- **MoonBit support inside agent-cli's crates**: one repository, but its gate would carry two toolchains, and a MoonBit change would wait on Flux.
