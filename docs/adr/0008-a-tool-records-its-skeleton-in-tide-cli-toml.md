# A tool records its skeleton in tide-cli.toml

`tide-cli upgrade` needs the skeleton a tool was made from, to refuse a tool `tide-cli new` did not make (`no_skeleton`) and one a newer tide-cli made (`newer_skeleton`), as agent-cli's does from its `agent-cli.toml`. So `new` writes tide-cli.toml, unheaded, holding the tool's name and the skeleton's version; `upgrade` and `add` read it, and raise its `skeleton` to theirs, last, after every file they write. A tool `new` made before it wrote one is upgraded once tide-cli.toml is written by hand at skeleton 1: the refusal's fix says so.

## Considered Options

- **The headers' versions as the record**: a tool may delete every header, and the newest header is not the skeleton the tool was brought to; the record would be many facts, not one.
- **A key in `moon.mod`**: `moon.mod` is a seed, the tool's own, which `upgrade` never writes.
