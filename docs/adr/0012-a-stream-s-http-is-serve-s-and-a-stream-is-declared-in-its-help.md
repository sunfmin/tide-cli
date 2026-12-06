# A stream's HTTP is serve's, and a stream is declared in its help

`tide-cli add stream` gives a tool the rules of `tide-cli help streams`. The runtime `stream/` holds what a stream is whatever carries it: `Events`, each event one line `{"event": …}` written through, `Closed` once its reader is gone, and the run here, stdin as the input and stdout as the events, the answer printed last.

A tool with `stream` and without `serve` has no HTTP, so a stream's HTTP lives in `serve/`, beside the rest of the tool's HTTP: `serve` takes the paths of streams and a callback given the request, the body's reader and the response's writer, and `call_stream` is the client. Neither runtime knows the other's types: the tool's `service` joins them.

The client is the socket's own: `moonbitlang/async`'s HTTP client reads no response before the request's body ends, and a stream's two bodies flow at once.

A command declares itself a stream once, `stream=true` in its help: its page says so, the binary runs it as a stream, and `serve` routes its path as one and `help api` marks it. `changes` is a stream in a tool with `db` and `stream`; without `--follow` its one line is its answer, as before.

`handle` takes the input and the events as arguments with defaults, an empty input and events no one reads, so a command that is not a stream is called as before.

A new tool's example stream is `count`, the lines and bytes of stdin. Its refusal `bad_input`, a NUL byte, shows a refusal mid-stream. `closed` exits 13 and `bad_input` 14, status 499 and 400. The skeleton is 5.

## Considered Options

- **The HTTP of streams in `stream/`, `serve/` routing to it**: `serve` would hand over its connection, and its request id, log line and drain would be split across two runtimes.
- **A list of the stream commands in the binary**: a second home beside the help, which `serve`, `help api` and the client read.
- **`changes --follow` with `db` alone**, as agent-cli has it: it needs `stream`'s events, so it comes with `stream`.
