# The capabilities run on moonbitlang/async and mooncakes drivers

agent-cli's runtime is `rusqlite`, `tiny_http`, `ureq` and a Postgres store. On MoonBit's native target, each capability rests on a library pinned below, each checked on mooncakes.io (`moon view`) and linked in a native probe on this Mac (SQLite opened in memory and written; the HTTP client reached a closed port and answered `Connection refused`; the Postgres client compiled).

| capability | library | missing |
|---|---|---|
| database, SQLite | `moonbitstack/moonsqlite@0.4.3`: the SQLite amalgamation vendored, native and js | none known |
| database, Postgres | `moonbit-community/postgres@0.1.4`: pure MoonBit, async client and pool, TLS | a 0.1 release |
| serve, server and client | `moonbitlang/async@0.22.11`, its `http` (`Server::run_forever`, `get`, `post`) | none known |
| jobs | a row in the store, its runner a process of `moonbitlang/async/process` | no library: tide-cli's runtime |
| streams | one JSON line per event over `moonbitlang/async`'s HTTP and stdout | no library: tide-cli's runtime |
| sessions, operators, support | signing and hashing (`moonbitlang/x@0.5.7` has `crypto`, `jwt`, untried) | deferred |

Sessions, operators and support are deferred: built after the others, once their signing library has been tried.

`moonbitlang/async` is async throughout, while agent-cli has no async runtime: in MoonBit `handle` is an `async fn`, the binary's `main` too.

## Considered Options

- **`mizchi/sqlite@0.3.1`, `daqing/sqlite@0.4.0`**: they link the host's libsqlite3; moonsqlite vendors it, so the gate needs none installed.
- **`mattn/postgres@0.10.7`**: libpq through C; the pure-MoonBit driver needs no C library.
