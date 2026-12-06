# A new tool carries copies of tide-cli's help and output packages

`tide-cli new` writes a tool whose binary is built on tide-cli's help library and output contract (ADR 0004). moon 0.1.20261126 takes a dependency from mooncakes.io or from a local path; tide-cli is published on neither, and a path names one machine's checkout. So `new` writes `help/` and `output/` into the tool as tide-cli has them, each file headed as the skeleton's: `upgrade` rewrites them when tide-cli's change, as agent-cli's tools take agent-help pinned to its commit.

The tool's pure package holds its `Answer`'s lists as `FixedArray`: `moon prove` on that moon cannot read an `Array` in an enum's payload (`unbound type symbol 'array'`), and a `FixedArray` it reads.

## Considered Options

- **A path dependency on tide-cli's checkout**: the tool's gate would pass only where that checkout is.
- **Publishing tide-cli's help package to mooncakes.io**: a release of the library, which no decision has made: ADR 0006 releases the binary, not the library.
