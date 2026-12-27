# tide-cli

tide-cli brings the Rust manual and generator from agent-cli (`sunfmin/agent-cli`) to MoonBit. Run `tide-cli help all` for the rules or `tide-cli new --help` to start a tool. `docs/adr/` records how the agent-cli rules map to MoonBit, starting with ADR 0001.

## Install

On macOS 14 or later on arm64 (Apple silicon) or on Linux, run `brew install sunfmin/tap/tide-cli`. On Windows, run these commands in PowerShell.

```powershell
scoop bucket add sunfmin https://github.com/sunfmin/scoop-bucket
scoop install sunfmin/tide-cli
```

Or a Linux or Windows archive from [GitHub Releases](https://github.com/sunfmin/tide-cli/releases), checked against its `SHA256SUMS`. [The release topic](rules/topics/release.md) has the platforms. Then run `tide-cli --help`.

Working on a generated tool takes Git and Bash (Git Bash on Windows). Its full gate also needs slimfit, docfit, truefit and sendoff 0.1.0 or newer on macOS.

## Where things are

- `help/`: the help library. A tool writes its help on its types (each command, an enum of refusal codes, a topic); the manual answers `--help`, `<command> --help`, `help <topic>` and `help all`, parses argv from the same description, and `check` is the one test that keeps it whole.
- `output/`: the one writer of stdout: words, JSON with `--json`, help; a broken pipe a quiet end.
- `rules/` combines the common parts of agent-cli pinned by `.agent-cli-rev` in `rules/agent-cli/` with `rules/topics/`. The manual omits the archived workflow. Tests check the pinned copies and the generated `skills/tide-cli/SKILL.md`.
- `skeleton/`: what `tide-cli new` writes: each file's template under `skeleton/templates/`, `{{name}}` the tool's name, with tide-cli's own `help/`, `output/`, release script and workflow copied as they are; the header that marks a file the skeleton's; the name's rule and the refusal codes.
- `skeleton/` also plans `upgrade` and `add`, pure: a tool's files and its tide-cli.toml in, the files to write and those to leave out, each with why.
- `db/`, `postgres/`: the runtimes of the store, `db` on SQLite, `postgres` on Postgres: opened and migrated, each read and write one transaction, the `changes` and their cursor, the export. `add` copies each with its tests.
- `serve/` (`handle` over HTTP), `stream/`, `jobs/`, `session/`, `operators/`, `support/`, `converge/`: the runtimes of those capabilities, each holding its topic's rules; `add` copies each with its tests.
- `drift/` groups `doctor` findings and fixes into tasks for `next`.
- `setup/`: the effects: `new` reads the target, writes the files and runs `git init`, `slimfit init`, `docfit init` and `truefit check` there; `upgrade` and `add` read a tool's files and write what the plan says, each beside itself then moved over it; `doctor` reads a tool's files and agent-cli's newest commit.
- `cmd/main/`: the binary, `tide-cli`: `--help`, `help <topic>`, `help all`, `new`, `upgrade`, `add`, `doctor` and `next`; its tests run it on tools they write into a temp directory, and those tools' `./gate.sh`.
- `examples/plans/`: a tool wired to the help library and the output contract; its tests run its real binary.

## Build and run

- `moon run cmd/main -- help all`: prints the whole manual (after `. scripts/moon-path`; native target).
- `moon run examples/plans -- --help`: the example tool's index.
- One director coordinates work with `ringmaster` in one directory on one branch, runs `./gate.sh` and `./slow.sh` once and pushes the default branch when both pass. Record leftover work in GitHub issues.
- To assign a tool's drift fixes, review `tide-cli next --plan` in the tool's directory, then run `tide-cli next --plan | ringmaster plan --crew 'fix drift' --plan-file -` from the director's Rex pane.
- Only when the owner asks for a release, run `sendoff plan tide-cli`. Review the commits, versions, order and any refusals, then run `sendoff run <plan id>`.
