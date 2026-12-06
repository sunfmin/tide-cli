# A session is a chain of refresh tokens in db, verified by every request

`tide-cli add session` gives a tool the rules of `tide-cli help sessions` on ADR 0009's libraries. Its runtime `session/` keeps a session as a row, `sessions`, and its refresh tokens as their SHA-256, `session_tokens`, each traded once for the next: a chain. Logging out, revoking, or a refresh token used again ends the chain, by marking the row ended in one write.

An access token carries its user and its session's id, and the authenticator reads the session in the store on every request, so a chain ended on one server is refused on every server sharing the store, in the token's time. A revoke ends every chain of its user and needs no table of its own.

`jwt.decode` takes one key: the runtime tries each of `<NAME>_SESSION_KEYS` in turn, going on past a failed signature only. A refresh token is found by its hash's index, so no secret is compared and `mooncrypt` is not imported.

`session` requires `db` and `serve`: `add` refuses a tool without them `needs_capability`, naming what it lacks, rather than adding them, as the topic says. Its runtime runs on `db`'s synchronous transactions, as `jobs/` does, so a tool on `postgres` cannot take it yet.

The login stays the tool's own: `add` writes it as a stub refusing `no_login`. `serve`'s runtime hands the tool each request's path and bearer token; open paths (`/login`, `/session/refresh`, `/session/logout`) are not authenticated. A local run's caller is `Operator`. The skeleton is 8.

## Considered Options

- **A revocations table, a user and a time**: an access token's chain is read anyway, and a revoke that ends every chain refuses the same tokens.
- **`add session` adding `db` and `serve`, as `add jobs` adds what it needs**: a tool with neither a store nor `serve` has chosen not to serve anyone; refused, its author is told what it lacks and decides.
- **Authentication before the body is read**: a body that is not a request is `bad_request` on any path, as without sessions.
