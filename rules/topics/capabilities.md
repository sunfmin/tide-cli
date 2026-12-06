Every tool has the core; a database, a server, jobs, streams, sessions, operators and support are capabilities it chooses, and a tool that does not need one does not take it.

- **The core**, in every tool: the pure packages, `handle` ([handle](help:handle)), the help, the gate, the fits (slimfit, truefit, docfit).
- **The capabilities**: `db` ([database](help:database)), `postgres`, the same store on Postgres for many servers sharing one database ([database](help:database)), `serve` ([serve](help:serve)), `jobs` ([jobs](help:jobs)), `stream` ([streams](help:streams)), `session` ([sessions](help:sessions)), `operators` ([operators](help:operators)), `support` ([support](help:support)). A tool has one store, `db` or `postgres`, never both. `jobs` needs a store; `session` and `operators` need a store and `serve`; `support` needs a store, `serve`, `session` and `operators`.
- The rules of the database, HTTP and listening hold only for a tool with a store or `serve`; a core tool has none of them.
- A tool records its choice in a file at its root, so what it chose is read, never guessed.

## The libraries

On MoonBit's native target each capability rests on one library, pinned in the tool's `moon.mod`:

- `db`: `moonbitstack/moonsqlite@0.4.3`, SQLite vendored, so no host library is needed.
- `postgres`: `moonbit-community/postgres@0.1.4`, a pure MoonBit async client and pool.
- `serve`: `moonbitlang/async@0.22.11`, its `http` server and client.
- `jobs`: a row in the store, its runner a process of `moonbitlang/async`'s `process`.
- `stream`: one JSON line per event over `moonbitlang/async`'s HTTP and stdout.
- `session`, `operators`, `support`: deferred until their signing library is tried.

That runtime is async throughout: `handle` is an `async fn`, the binary's `main` too.

## The runtime

What every tool would otherwise write again (opening and migrating the store, the HTTP transport and server, the job runner, the stream) belongs in one runtime, kept in tide-cli, which a tool depends on pinned to a version, with only the capabilities it chose. tide-cli has no runtime yet: until it does, a tool that needs a capability builds it on the library above, in its effect package, by the rules of its topic.

A tool's repository holds only its own code: its `Request` and `Answer`, its `handle`, its list of migrations, its commands. Once the runtime exists, never a copy of it: code copied into each tool and edited there cannot be brought back to one home.
