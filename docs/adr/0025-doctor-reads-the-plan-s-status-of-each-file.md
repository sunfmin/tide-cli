# doctor reads the plan's status of each file

ADR 0020 has `add` and `upgrade` share one plan. `doctor` sorted a tool's files against the skeleton a second time, in `drift/`. It took the tool's name from `moon.mod`'s module, where the plan takes it from tide-cli.toml, and it wrote the fix for an edited file again.

So the skeleton answers one status of each file of a tool (`@skeleton.statuses`): current, missing, written by an older skeleton, edited under its header, the tool's own, a file of an unrecorded capability, or a file this skeleton no longer writes. It reads the name and the capabilities once, from tide-cli.toml, and falls back to `moon.mod`'s module where there is no record or it names none. Each status carries its finding and its fix.

The plan writes or leaves files by these statuses (a missing test of a file it leaves is left too, as it may not compile against the tool's own), and `doctor`'s `edited` and `skeleton` findings render them. `drift/` no longer parses headers or hashes.

## Considered Options

- **`drift/` keeps its sorting, held to the plan's by a test.** The test would still let the two copies of the prose drift apart, and the name would still be read twice.
- **The status carries no prose, and each reader words it.** The fix for an edited file would then be written in two places again.
