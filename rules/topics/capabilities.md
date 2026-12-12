Every tool has the core; a database, a server, jobs, streams, sessions, operators and support are capabilities it chooses, and a tool that does not need one does not take it.

- **The core**, in every tool: the pure packages, `handle` ([handle](help:handle)), the help, the gate, the fits (slimfit, truefit, docfit).
- **The capabilities**: `db` ([database](help:database)), `postgres`, the same store on Postgres for many servers sharing one database ([database](help:database)), `serve` ([serve](help:serve)), `jobs` ([jobs](help:jobs)), `stream` ([streams](help:streams)), `session` ([sessions](help:sessions)), `operators` ([operators](help:operators)), `support` ([support](help:support)). A tool has one store, `db` or `postgres`, never both. `jobs` brings `db` and `stream`; `session` and `operators` need `db` and `serve`; `support` needs `db`, `serve`, `session` and `operators`. So a tool on `postgres` has none of these four: `tide-cli add` refuses them `one_store`, naming the new tool to add them in, never `db` beside `postgres`.
- The rules of the database, HTTP and listening hold only for a tool with a store or `serve`; a core tool has none of them.

## The libraries

On MoonBit's native target each capability but `support` rests on one library, pinned in the tool's `moon.mod`:

- `db`: `moonbitstack/moonsqlite@0.4.3`, SQLite vendored, so no host library is needed.
- `postgres`: `moonbit-community/postgres@0.1.4`, a pure MoonBit async client and pool.
- `serve`: `moonbitlang/async`'s `http` server and client, which the moon `.moon-version` pins ships in its core: no module to pin.
- `jobs`: a row in the store, its runner a process of `moonbitlang/async`'s `process`.
- `stream`: one JSON line per event over `moonbitlang/async`'s HTTP and stdout.
- `session`, `operators`: `moonbitlang/x`'s `jwt` and `crypto`, and core's `env.rand`.

That runtime is async throughout: `handle` is an `async fn`, the binary's `main` too.

## The runtime

What every tool would otherwise write again (opening and migrating the store, the HTTP transport and server, the job runner, the stream) belongs in one runtime, kept in tide-cli, with only the capabilities a tool chose. `tide-cli add <capability>` copies it into the tool and records the choice, and `tide-cli upgrade` rewrites the copy. Until tide-cli adds a capability (`tide-cli add --help` lists those it does), a tool that needs it builds it on the library above, in its effect package, by the rules of its topic.

A tool's own code is its `Request` and `Answer`, its `handle`, its list of migrations, its commands. The runtime's copy is never edited in the tool: code edited in each tool cannot be brought back to one home.
