# A job is a row, its runner a process, and jobs brings db and stream

`tide-cli add jobs` gives a tool the rules of `tide-cli help jobs`. The runtime `jobs/` holds what a job is whatever its command: its row in the store, beside the runtime's own `changes`; the queue; claiming a job under the number that may run at once, kept in `store_config`; the runner's lease, beaten while it runs and read by every reader, so a job past it reads `lost` with nothing running; each step checkpointed once done, so the runner that takes a lost job on skips what is done; a step that cannot be repeated marked begun first, so a job lost there fails; and its events, which `job follow` reads.

The runtime knows a job's command only as JSON: the tool's `service` turns it back into a `Request`, runs it, and keeps its `Answer`'s JSON. `db/` makes a runtime's own tables as it opens the store, given as `tables`, beside its `changes`; `jobs/` imports `db/`, and `add` renames that import to the tool's module.

A job command is declared in `core`, `Request::job`, as the rule says; its help says so in words. `job` is a stream, so `job follow` streams, and its other verbs answer one line. `job run`, the runner, is a verb of `job` the binary answers itself: no `Request` holds it, and the paths `serve` derives leave it out.

A runner is the tool's binary, spawned through `/bin/sh` in the background with nothing on its standard streams: it outlives the CLI or `serve` that spawned it, and no process is left a zombie for `serve` to wait on. Its row records its process id, read from the C library, so a lease is beaten only by the runner that holds it.

`jobs` needs a store and a stream, and `add jobs` adds `db` and `stream` with it, as it would any capability a capability needs. A new tool's example job is `tick`, a step each 100 ms; its refusals are `no_job` 15, `not_lost` 16, `canceled` 17 and `job_failed` 18, and a wait that times out exits 19. The skeleton is 6.

## Considered Options

- **`add jobs` refused without `db`**: the order of two commands would matter for nothing; when `postgres` comes, `jobs` needs a store, either one, and this choice is made again.
- **`job follow` only with `stream`**, as `changes --follow`: following a job is the rule itself, not an option of it.
- **The runner as `spawn_orphan`**: the process `serve` spawned stays its child, a zombie once it ends, unless a task waits on it.
