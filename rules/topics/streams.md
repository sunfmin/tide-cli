A tool with `stream` has commands whose output is a stream: one JSON event per line, the last line its answer.

`tide-cli add stream` adds the capability to a tool `tide-cli new` made: the runtime `stream/`, its events, `closed` and its run here, and with `serve` the HTTP of streams in `serve/`, each with its tests; and `count`, the example stream, for the tool's own to replace. With `db`, `changes` is a stream, whose events `--follow` emits.

- Each command declares itself a stream or not, once, in its help (`stream=true`): its page says so, the binary runs it as one, and `serve` streams its path.
- A stream command's stdout is NDJSON: one `{"event": …}` per line, then its `Answer` as the last line. The exit code is derived from that last line, as any command's is from its answer ([output](help:output)).
- Its `handle` also takes a reader and an event sink. Locally the reader is stdin and the sink is stdout. The reader is fed a chunk at a time, so a stdin of any length streams through in bounded memory.
- An event that cannot be written, its reader gone (`| head -1`, a client that left), refuses `closed`: the command stops there and the process ends quietly, nothing on stderr.
- Remotely, the client sends a chunked request body, the `Request` as its first line and then stdin as it is read, and the server answers a chunked body, status 200, each line as it is emitted: both NDJSON, the answer byte for byte what the CLI prints locally. Both bodies flow at once, over `moonbitlang/async`'s HTTP.
- `<name> help api` marks each stream's path.
- `job follow` streams a job's events by reading them from the database ([jobs](help:jobs)), and `changes --follow` the store's changes as their writes commit, polling the store ([database](help:database)). Served, a follow whose client left ends at its next event.
- No SSE, no WebSocket. A browser client, once one exists, gets an SSE encoding derived from the same events.
