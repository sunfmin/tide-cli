## In MoonBit

`tide-cli add db` adds the capability to a tool `tide-cli new` made: the runtime `db/`, its tests, and the store's commands, so the tool writes only its migrations (`core/migrations.mbt`) and its writes, each through `store.write`.

- SQLite is `moonbitstack/moonsqlite`, which vendors it, pinned in the tool's `moon.mod`. An immediate transaction is `BEGIN IMMEDIATE`.
- tide-cli's runtime is async throughout, on `moonbitlang/async`, its stores too: where the rules above say the runtime is synchronous, with no async runtime, that is agent-cli's own runtime.
- On Postgres the client is `moonbit-community/postgres`, a pure MoonBit async client and pool; `tide-cli add postgres` adds it as `add db` adds SQLite, and a refusal never shows the URL's password.
- That client connects over TCP only, so a test's throwaway cluster listens on a free loopback port, not a unix socket: `initdb` into a temp directory and `pg_ctl` started there, stopped and removed when the test ends.
