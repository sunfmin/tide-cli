# tide-cli

agent-cli's MoonBit version. agent-cli (`sunfmin/agent-cli`) is the rules, and the generator, for command-line tools written in Rust whose first reader is an AI agent; tide-cli is the same for tools written in MoonBit. It will hold:

- the rules, as its own help, and the skill generated from that help;
- a help library, the counterpart of agent-cli's `agent-help`;
- `new`, which sets a tool up whole with its gate green;
- `doctor` and `next`, which answer a tool's drift from the rules;
- `upgrade` and `add`;
- the runtime of the capabilities (database, server, jobs, streams, sessions, operators, support);
- release.

What each agent-cli rule and part becomes, and the order the layers are built in, is decided in `docs/adr/`, starting at ADR 0001. Today the binary only names itself.

## Build and run

- `moon run cmd/main`: runs the binary (MoonBit at the version `.moon-version` pins, native target).
- `./gate.sh`: everything a change must pass before it lands.
