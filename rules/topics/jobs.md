A tool with `jobs` runs a long command as a job: a row of its database, run by a process of its own, answered at once and followed later.

`tide-cli add jobs` adds the capability to a tool `tide-cli new` made, with `db` and `stream`, which it needs: the runtime `jobs/`, the queue, the runner, its lease and its steps, with its tests; and `tick`, the example job, for the tool's own to replace. A job command's code runs each step through `job.step` and emits through `job.emit`.

- Each command declares itself quick or a job, in its pure package; its help says which.
- A job command answers at once `{"job": "<id>", "status": "queued"}` with exit 0. With `--wait` it waits and answers the job's final `Answer`; `--timeout <seconds>` bounds the wait, and a timeout answers the job's state, `"timed_out": true`, under an exit code of its own.
- A job is a row of the tool's database, run by `<name> job run <id>` in its own process, spawned detached with `moonbitlang/async`'s `process` by the CLI or by `serve`, with the same code.
- Its subcommands: `job list`, `show`, `wait`, `follow`, `cancel`, `resume`. `run` is the binary's own, never sent to a server. `follow` is a stream ([streams](help:streams)): the job's events, kept in the database as its command emits them, then its answer.

## Lost and resumed

- The runner beats a lease in the job's row. A job past its lease is lost, and any command that reads it answers so: none has to be running to notice.
- A job is written in idempotent steps, each checkpointed in the database, so the runner that takes a lost job on continues from the last one done.
- A runner takes the job it was spawned for, else the oldest job queued or lost; `job resume <id>` queues a lost job again and spawns its runner at once.
- A step that cannot be repeated (a payment, a message sent) fails the job if it was lost there, with the fix: run it again.
- `serve` resumes its own lost jobs when it starts.

## How many run

- At most N jobs run at once: by default half the cores, set by a flag or `<NAME>_JOBS` and kept in the database's config. The rest queue.
- Each runner, as it ends, takes the next queued job. There is no daemon: the queue is the database, and the runners are processes.
