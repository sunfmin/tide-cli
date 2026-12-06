# Operators hold hashed credentials, an audit the store keeps, and plans confirmed once

`tide-cli add operators` gives a tool the rules of `tide-cli help operators`. Its runtime `operators/` keeps each credential as a row of `operator_credentials`: its token, `op_` and 32 random bytes, kept as its SHA-256 and found by that hash's index, so no token is compared and a revoke on one server is refused on every server sharing the store.

The roles are the core's `Role`, ordered by `Role::rank`; `Request::rule` is one exhaustive `match`, each command's least role and whether its call is audited, so a command added to `Request` without them does not compile under the gate's `--deny-warn`. `Caller::refusal` refuses `role_needed` before `handle` runs; revealing personal fields takes `admin`. A local run's caller is `here`, the operator `local`, every role its own.

The audit is a table whose triggers raise on every `UPDATE` and `DELETE`: the store refuses them, not the runtime. `handle` wraps the tool's `answered` and appends one row for each call of a write, or of a read that reveals, in a write of its own after the answer, so a refused call is kept too; a call refused by the authenticator is kept as `anyone`'s.

A plan is the words of what an irreversible command would do, kept with its operator and its request without `--confirm`. Confirming reads it, decides the words again and compares them in the same write that runs the command, once; a refusal leaves that write before anything is written. A plan is good for 10 minutes.

A personal field's type is the core's `Personal`, written as its first character and `***` unless revealed; a credential's changes leave its contact out. `operators` requires `db` and `serve`, refused `needs_capability`, and `session` and `operators` refused each other `not_with` until ADR 0017 put them together. The skeleton is 9.

## Considered Options

- **The audit row in the write's own transaction**: a refused call has no write, and a dry run rolls its back.
- **A plan as a hash of the rows it reads**: the words are what the operator read and confirmed, and they name each credential it ends.
- **`operators` beside `session` now**: where a user stands among the roles is `support`'s to decide; until then a tool takes one authenticator.
