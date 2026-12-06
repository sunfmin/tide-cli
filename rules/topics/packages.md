A tool is one moon module in MoonBit: pure packages decide, one effect package acts, a thin binary carries the command to it.

- **Pure packages**, as many as the domain has parts. No I/O: a pure package imports nothing that reads or writes the world (`moonbitlang/core/env`, `moonbitlang/core/async` and its packages). Clock, environment and randomness arrive as arguments. Each sets `"proof-enabled": true` in its `moon.pkg` ([prove](help:prove)).
- **One effect package**, holding `async fn handle(Request) -> Answer` ([handle](help:handle)). It reads the world, asks the pure packages what to do, and does it.
- **One binary package**, `cmd/main`, `pkgtype(kind: "executable")`: parse, `Request`, the transport, `Answer`, print, exit code. moon names the executable after its directory, so the tool's name is given where the binary is installed.

## Pure and effect

- A package is pure or it is not: no package is mostly pure. When a change would put I/O in a pure package, the effect package reads it and passes what it read in as an argument.
- A table is an enum, each fact a variant: a variant left out of a `match` fails `moon check --deny-warn` (`partial_match`), so no fact goes missing silently.
- A bound is a type whose only constructor checks it (a key's length, a value's size, a version from 1): a struct whose fields are private to its package. Every later function takes the type, so nothing out of bounds gets past the edge.
- When a format is small (a file format, a number kind), own its reader in a pure package rather than depend on a library `moon prove` cannot check, and record why in a decision. Refuse past a fixed width (`too_large`) rather than add a big-number dependency or wrap.
- A reader the effect package feeds a chunk at a time lets it choose: whole below a threshold, streamed above, never the whole of stdin read before it decides.
- The answer is printed by the one writer of [the output contract](help:output), a broken pipe a quiet end.

## Deep packages

- A pure package earns its place by depth: much deciding behind few functions, where its interface is all a caller must know, contracts, call order and refusals included.
- Run the deletion test: were the package gone, would every caller re-check what its contracts and types now carry? If not, it only passes through; fold it into its caller.
- When a package's shape is in question, design it twice: sketch two unlike interfaces (the fewest functions; the effect package's commonest call made one line) and keep the one whose contracts stay smallest while callers need nothing more.
- Read the `.mbti` diff that `moon info` writes after each change: a change there is a change to what the package offers.

## Dependencies

Dependencies stay few: the toolchain's `moonbitlang/core` (its `argparse`, `json`, `env` and `async`), tide-cli's help package, and, for a tool that chose a capability, the library its topic names ([capabilities](help:capabilities)), each pinned to a version in `moon.mod`.

Reach other systems through their own CLIs, one function per command, the only place that builds its command line. No SDKs, no tokens handled. That function is a real seam, filled twice, by the command and by its stand-in on `PATH`, so it needs no trait: a trait with one implementation is indirection, not a seam.
