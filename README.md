# tide-cli

agent-cli's MoonBit version. agent-cli (`sunfmin/agent-cli`) is the rules, and the generator, for command-line tools written in Rust whose first reader is an AI agent; tide-cli is the same for tools written in MoonBit. It will hold:

- the rules, as its own help, and the skill generated from that help;
- a help library, the counterpart of agent-cli's `agent-help`;
- `new`, which sets a tool up whole with its gate green;
- `doctor` and `next`, which answer a tool's drift from the rules;
- `upgrade` and `add`;
- the runtime of the capabilities (database, server, jobs, streams, sessions, operators, support);
- release.

What each agent-cli rule and part becomes, and the order the layers are built in, is decided in `docs/adr/`, starting at ADR 0001. Built so far: layers 1 to 5 (the help library and output contract, the manual and skill, `new`, `doctor` and `next`, `upgrade` and `add`), and of layer 6 the capabilities `db`, `postgres`, `serve`, `stream`, `jobs`, `session`, `operators` and `support`.

## Install

On Linux (x86_64 or ARM64) and macOS (Apple silicon), use Homebrew.

```sh
brew install sunfmin/tap/tide-cli
tide-cli --version
```

On Windows x64 or Windows 11 on ARM, use Scoop in PowerShell. Windows on ARM runs the x64 build through emulation.

```powershell
scoop bucket add sunfmin https://github.com/sunfmin/scoop-bucket
scoop install sunfmin/tide-cli
tide-cli --version
```

You can also download a Linux tarball or Windows ZIP from [GitHub Releases](https://github.com/sunfmin/tide-cli/releases). Verify the archive against that release's `SHA256SUMS` before extracting it.

Run `tide-cli --help` to explore the commands. To work on a generated tool, use Git and Bash (Git Bash on Windows) and source `scripts/moon-path` in the project to find or install MoonBit. The full gate also uses slimfit, docfit and truefit, currently distributed for macOS.

## Where things are

- `help/`: the help library. A tool writes its help on its types (each command, an enum of refusal codes, a topic); the manual answers `--help`, `<command> --help`, `help <topic>` and `help all`, parses argv from the same description, and `check` is the one test that keeps it whole.
- `output/`: the output contract: one JSON object on stdout, a refusal `{"error": "…"}` with exit 1, a broken pipe a quiet end.
- `rules/`: the rules, tide-cli's manual: each topic's parts, agent-cli's common part in `rules/agent-cli/` at the commit `.agent-cli-rev` pins, then tide-cli's in `rules/topics/`. Its tests hold the copies to that commit and `skills/tide-cli/SKILL.md` to the manual, each naming the command that rewrites it.
- `skeleton/`: what `tide-cli new` writes: each file's template under `skeleton/templates/`, `{{name}}` the tool's name, with tide-cli's own `help/`, `output/`, release script and workflow copied as they are; the header that marks a file the skeleton's; the name's rule and the refusal codes.
- `skeleton/` also plans `upgrade` and `add`, pure: a tool's files and its tide-cli.toml in, the files to write and those to leave out, each with why.
- `db/`, `postgres/`: the runtimes of the store, `db` on SQLite, `postgres` on Postgres: opened and migrated, each read and write one transaction, the `changes` and their cursor, the export. `add` copies each with its tests.
- `serve/`: the runtime of the capability `serve`, a tool's `handle` over HTTP: the server on loopback, each path derived from the manual, `/healthz` and `/readyz`, the drain on SIGTERM, the request id and the line logged for each request, files as `multipart/form-data`, and the client `--server` uses. `tide-cli add serve` copies it into the tool, its tests with it.
- `stream/`, `jobs/`, `session/`, `operators/`, `support/`: the runtimes of those capabilities, each holding its topic's rules; `add` copies each.
- `drift/`: `doctor` and `next`, pure: a tool's files in, each rule's findings with their fixes out, and the same as factorium's idle tasks.
- `setup/`: the effects: `new` reads the target, writes the files and runs `git init`, `slimfit init`, `docfit init` and `truefit check` there; `upgrade` and `add` read a tool's files and write what the plan says, each beside itself then moved over it; `doctor` reads a tool's files and agent-cli's newest commit.
- `cmd/main/`: the binary, `tide-cli`: `--help`, `help <topic>`, `help all`, `new`, `upgrade`, `add`, `doctor` and `next`; its tests run `new` into a temp directory and the new tool's `./gate.sh` there, `upgrade` on a tool made older and its gate after, and `doctor` against fixture tools, one per finding.
- `examples/plans/`: a tool wired to the help library and the output contract; its tests run its real binary.

## Build and run

- `moon run cmd/main -- help all`: prints the whole manual (after `. scripts/moon-path`; native target).
- `moon run examples/plans -- --help`: the example tool's index.
- `./gate.sh`: everything a change must pass before it lands.
