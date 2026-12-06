A tool with `db` keeps its own data in one SQLite database that belongs to `handle`, not to a server, so a local run and a served one read and write the same way.

`tide-cli add db` adds the capability to a tool `tide-cli new` made: the runtime `db/`, which holds every rule below, its tests, and the store's commands, so the tool writes only its migrations (`core/migrations.mbt`) and its writes, each through `store.write`.

A tool chooses one store when it is built: `db`, SQLite, for a tool whose data lives on the machine it runs on; `postgres`, below, for a tool that runs as many `serve` processes reading and writing the same data at once. Its migration steps are written in one SQL dialect, so a tool has one store, never both.

- SQLite through `moonbitstack/moonsqlite`, which vendors it, at the one version the tool pins; the journal in WAL mode.
- A write is one transaction: the database's data is never written by temp file and rename ([state](help:state)), and a kill leaves the transaction whole or not begun.
- A write that reads first takes the write lock first: its transaction is `BEGIN IMMEDIATE`. A deferred one reads under a shared lock, and when another write commits before it writes, SQLite refuses it `database is locked` at once, whatever the busy timeout, since what it read is stale.
- The default path is in the XDG data directory, `$XDG_DATA_HOME/<name>/<name>.db` (`~/.local/share` when unset); `--db <path>` or the environment variable `<NAME>_DB` overrides it.
- `handle` reads it again on each request, holding nothing between them.
- A write's `--dry-run` ([state](help:state)) runs the write's own transaction, its reads and its decision, and rolls it back: it answers as the write would, from what the store holds, and reads no credential, no network, no environment but what finds the store.

## Migrations

- Opening the database migrates it, idempotently. Its version is SQLite's `user_version`; the steps are an ordered list in a pure package, step `n` taking the store from version `n - 1` to `n`, each step and its `user_version` written in one transaction. Processes that open it at once each wait their turn, so it is made and migrated once.
- A store at a version newer than the binary knows is refused: `store_newer`, its fix to upgrade the tool. It is never written by an older binary.
- Steps are only appended: a released step is never edited, since stores already past it will not run it again.

## Changes

- A write that changed something appends, in its own transaction, one row per thing it changed to a table `changes`: `{cursor, at, kind, id, from, to}`, `from` and `to` its JSON before and after, `null` for one created or deleted. A write that changed nothing and a `--dry-run` append nothing.
- The cursor is opaque: a string the tool hands out and takes back, which a caller never compares or parses.
- A read answers the store's cursor beside its data, read in the same transaction. A caller reads once whole, then `<name> changes --since <cursor>`, missing no change and seeing none twice; `--follow` makes it a stream ([streams](help:streams)).
- Changes are kept for a retention the store's config holds; a write prunes those older as it appends, and a `--since` older than what is kept is refused `cursor_expired`, its fix to read the store whole again.

## Export

The schema is declared in code, and a `db` command answers the whole store as JSON (`<name> db export`), so the database is never a file only this tool understands.

## Postgres

`postgres` is the same store on Postgres, through `moonbit-community/postgres`, each rule above held the Postgres way.

- `--db <URL>` or `<NAME>_DB` is its connection string; it has no default, and with neither it is refused `no_store_url`.
- Its version is the one row of a table `store_version`; each migration step takes a transaction-scoped advisory lock (`pg_advisory_xact_lock`) and reads the version again, so servers that open it at once migrate it once.
- A write that reads first locks what it decides from before it reads: `SELECT … FOR UPDATE` for rows that exist, `LOCK TABLE … IN SHARE ROW EXCLUSIVE MODE` when it decides from rows that may not.
- `tide-cli add postgres` adds it as `add db` adds SQLite: the runtime `postgres/`, its tests, and the store's commands; with no default store it refuses `no_store_url` (exit 20), and a URL's password is never shown.
- Its tests run on a throwaway cluster of their own, `initdb` into a temp directory and `pg_ctl` started there on a free loopback port, since `moonbit-community/postgres` connects over TCP only, stopped and removed when the test ends: no container, no account, no server shared between tests.
