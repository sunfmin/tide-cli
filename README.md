# tide-cli

agent-cli's MoonBit version. agent-cli (`sunfmin/agent-cli`) is the rules, and the generator, for command-line tools written in Rust whose first reader is an AI agent; tide-cli is the same for tools written in MoonBit. It will hold:

- the rules, as its own help, and the skill generated from that help;
- a help library, the counterpart of agent-cli's `agent-help`;
- `new`, which sets a tool up whole with its gate green;
- `doctor` and `next`, which answer a tool's drift from the rules;
- `upgrade` and `add`;
- the runtime of the capabilities (database, server, jobs, streams, sessions, operators, support);
- release.

What each agent-cli rule and part becomes, and the order the layers are built in, is decided in `docs/adr/`, starting at ADR 0001. Built so far: layer 1, the help library and the output contract; the binary itself only names itself.

## Where things are

- `help/`: the help library. A tool writes its help on its types (each command, an enum of refusal codes, a topic); the manual answers `--help`, `<command> --help`, `help <topic>` and `help all`, parses argv from the same description, and `check` is the one test that keeps it whole.
- `output/`: the output contract: one JSON object on stdout, a refusal `{"error": "…"}` with exit 1, a broken pipe a quiet end.
- `examples/plans/`: a tool wired to both; its tests run its real binary.

## Build and run

- `moon run cmd/main`: runs the binary (MoonBit at the version `.moon-version` pins, native target).
- `moon run examples/plans -- --help`: the example tool's index.
- `./gate.sh`: everything a change must pass before it lands.
