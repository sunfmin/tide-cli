# postgres is db's interface, on a connection per transaction

`tide-cli add postgres` gives a tool the rules of `tide-cli help database`'s Postgres section. Its runtime `postgres/` offers what `db/` does by the same names (`open`, `Store::read`, `write`, `changes`, `dump`, `Tx::change`, `cursor`, the same `StoreError` and `no_store_url` beside it), and the tool imports it as `@db`: the store's commands, refusals and tests are the templates' `{{#store}}` sections, kept with either store, and only what differs (SQLite's default path, Postgres's URL with no default) is in `{{#db}}` or `{{#postgres}}`.

A `Store` holds only where the store is. Each read and write connects, runs its one transaction and closes: the driver's session needs its executor running in a task group, which nothing outlives, and `handle` holds nothing between requests anyway. Its bodies are `async`, as the driver is.

Opening takes `pg_advisory_xact_lock` for each step and reads `store_version` again under it, so processes that open a fresh store at once migrate it once. The first change of a write locks `changes` `IN SHARE ROW EXCLUSIVE MODE` until it commits, so cursors commit in the order they are handed out and `changes --since` misses none. A write that decides from rows locks them first, `SELECT … FOR UPDATE` or `Tx::lock`.

`moonbit-community/postgres@0.1.4` imports `moonbitlang/async@0.22.5`, a second event loop the tool's `moonbitlang/core/async` main cannot drive; `add postgres` imports `moonbitlang/async@0.22.11` beside it, which runs on core's. The driver connects over TCP only, so its tests' throwaway cluster listens on a free loopback port, its unix socket off.

A tool has one store: `add` refuses `one_store` when it would give a tool with one the other, `jobs` on `postgres` among them, since `jobs/` runs on `db/`'s synchronous transactions. The skeleton is 7.

`open` takes another runtime's `tables` as `db/`'s does. What the two keep alike is written once, in the package `store/` that `add` copies with either: the retention, a `--since` read as a cursor, a change as JSON, and the store contract, the behaviours (a dry run, a change once, `--since` complete, `store_newer`, `cursor_expired`, the export, another runtime's tables) that `db/`'s tests and `postgres/`'s both run from that one source.

## Considered Options

- **A store that keeps its connection open**: `open` would have to take the task group its executor runs in, a shape `db` does not have, so the templates would differ beyond the store's sections.
- **The runtime's `Tx` taking and answering `moondb`'s values**, as `db/` does: a conversion of every value both ways, when the tool's SQL already differs (`$1` for `?`).
- **`jobs` on Postgres now**: `jobs/` written again on async transactions; it waits for a tool that needs both.
