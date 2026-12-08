## In MoonBit

- The workspace is one moon module, each package a directory with its `moon.pkg`. What the rules above call a refinement is a contract `moon prove` proves ([prove](help:prove)), or a type whose only constructor checks it: a struct whose fields are private to its package.
- A pure package imports nothing that reads or writes the world: not `moonbitlang/core/env`, nor `moonbitlang/core/async` and its packages.
- The effect package holds `async fn handle(Request) -> Answer`.
- The binary package is `cmd/main`, `pkgtype(kind: "executable")`. moon names the executable after its directory, so the tool's name is given where the binary is installed.
- A table is an enum, each fact a variant: a variant left out of a `match` fails `moon check --deny-warn` (`partial_match`), so no fact goes missing silently.
- The dependencies are the toolchain's `moonbitlang/core` (its `argparse`, `json`, `env` and `async`), tide-cli's help package, and, for a tool that chose a capability, the library its topic names, each pinned to a version in `moon.mod`.
- The one place that builds another CLI's command line is a function per command, with no trait.
