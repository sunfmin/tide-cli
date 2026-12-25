Every tool has the core; a database, a server, jobs, streams, sessions, operators, support and bringing a target to a wanted state are capabilities it chooses, and a tool that does not need one does not take it.

## Which one a command needs

- It sets something up, installs, configures, provisions, connects, pairs, onboards or repairs it (a machine, an account, a repository, a tenant, a device), or says why that does not work: `converge` ([converge](help:converge)), not a sequence of steps.
- It keeps data of its own: `db`, or `postgres` where many servers share it ([database](help:database)).
- It is called from another machine: `serve` ([serve](help:serve)); by users who log in, `session` too ([sessions](help:sessions)); by staff with roles, `operators` ([operators](help:operators)).
- It runs longer than its caller waits: `jobs` ([jobs](help:jobs)).
- It reads or writes line by line as it goes: `stream` ([streams](help:streams)).
- Its users write in and are answered: `support` ([support](help:support)).

## What there is

- **The core**, in every tool: the pure packages, `handle` ([handle](help:handle)), the help, the gate, the fits (slimfit, truefit, docfit).
- **The capabilities**: `db` ([database](help:database)), `postgres`, the same store on Postgres for many servers sharing one database ([database](help:database)), `serve` ([serve](help:serve)), `jobs` ([jobs](help:jobs)), `stream` ([streams](help:streams)), `session` ([sessions](help:sessions)), `operators` ([operators](help:operators)), `support` ([support](help:support)), `converge`, a target brought to a wanted state from any other ([converge](help:converge)). A tool has one store, {const:STORES}, never both. {const:BRINGS}; {const:REQUIRES}. So a tool on one store has none of what needs the other ({const:STORE_REQUIRES}): `tide-cli add` refuses them `one_store`, naming the new tool to add them in, never one store beside the other.
- The rules of the database, HTTP and listening hold only for a tool with a store or `serve`; a core tool has none of them.

## The libraries

On MoonBit's native target the capabilities rest on these libraries; `add` imports their modules into the tool's `moon.mod` at the versions tide-cli's own `moon.mod` pins: {const:MODULES}.

- `db`: `moonbitstack/moonsqlite`, SQLite vendored, so no host library is needed.
- `postgres`: `moonbit-community/postgres`, a pure MoonBit async client and pool.
- `serve`: `moonbitlang/async`'s `http` server and client, which the toolchain ships in its core: no module to pin.
- `jobs`: a row in the store, its runner a process of `moonbitlang/async`'s `process`.
- `stream`: one JSON line per event over `moonbitlang/async`'s HTTP and stdout.
- `session`, `operators`: `moonbitlang/x`'s `jwt` and `crypto`, and core's `env.rand`.
- `converge`: none; it reaches the target only through the tool's own functions.

That runtime is async throughout: `handle` is an `async fn`, the binary's `main` too.

## The runtime

What every tool would otherwise write again (opening and migrating the store, the HTTP transport and server, the job runner, the stream) belongs in one runtime, kept in tide-cli, with only the capabilities a tool chose. `tide-cli add <capability>` copies it into the tool and records the choice, and `tide-cli upgrade` rewrites the copy. Until tide-cli adds a capability (`tide-cli add --help` lists those it does), a tool that needs it builds it on the library above, in its effect package, by the rules of its topic.

A tool's own code is its `Request` and `Answer`, its `handle`, its list of migrations, its commands. The runtime's copy is never edited in the tool: code edited in each tool cannot be brought back to one home.
