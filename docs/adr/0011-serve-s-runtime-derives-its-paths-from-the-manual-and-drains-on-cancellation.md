# serve's runtime derives its paths from the manual and drains on cancellation

`tide-cli add serve` gives a tool the rules of `tide-cli help serve`, auth and trusted proxies aside, held by the runtime `serve/`, copied into the tool as ADR 0010 copies `db/`. It rests on the `async` packages of moonbitlang/core (`http`, `socket`, `signal`, `stdio`), which this moon ships in core, so `add serve` imports no module.

The server knows none of the tool's types: the tool hands it its paths, a callback that answers a request's JSON with a status and an answer's JSON, and one that answers what the server refuses itself. The status of each refusal is derived beside its exit code, in the tool's core.

## Paths

The paths are the manual's, derived each time it is built: the help library's `Help::paths` answers `/<command>` for a command, `/<command>/<verb>` for each value its positional `verb` lists (a positional now lists its values, and parsing refuses another). The binary leaves out `serve` and `help`, which it answers itself; `help api` lists the same paths. A command added to the manual is served with no other edit. The client takes the path from the request's JSON, its `command` and `verb`.

## Drain

SIGTERM and SIGINT cancel the program (`set_global_cancellation_signals`). This reaches the accept loop alone, which closes the listener and marks the server draining. The connections are a task group of their own, shielded (`protect_from_cancel`): a request in flight is answered, and a connection already open answers `/readyz` `not_ready`.

The server waits for the requests in flight for at most 20 s, then cancels that group, which cuts each connection left, idle or being answered: closing one does not wake the task that reads it. The process ends by the signal, which the runtime raises again.

## Refusals and files

A loopback address that cannot be listened on, such as a port in use, is refused `listen_failed`, a code the topic did not name; `not_loopback` stays the refusal of an address that is not loopback. `--server` unreachable is `no_server`. Once it listens, `serve` writes `{"serving": "<url>"}` on stdout unbuffered: `println` held it until the process ended.

A file field names its part; the server writes each part to a directory of its own and rewrites the field to its path there, so `handle` reads a path served or local alike. A body is bounded by the largest file and 1 MiB of room for the request beside it.

The skeleton is 4, its template sections may nest, as `serve` with `db` needs.

## Considered Options

- **`Server::run_forever`**: cancelled, it cuts every connection: nothing in flight is answered, and `/readyz` never answers `not_ready`.
- **A list of the requests, one per variant, each giving its path**: a variant left out of the list is served by nothing, and no compiler or test says so.
- **`moonbitlang/async@0.22.11`, the module ADR 0005 pins**: the same packages are in this moon's core, which the store's runtime already uses.
