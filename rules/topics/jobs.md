## In MoonBit

`tide-cli add jobs` adds the capability to a tool `tide-cli new` made, with `db` and `stream`, which it needs: the runtime `jobs/`, the queue, the runner, its lease and its steps, with its tests; and `tick`, the example job, for the tool's own to replace. A job command's code runs each step through `job.step` and emits through `job.emit`.

- A runner is a process spawned detached with `moonbitlang/async`'s `process`, and its work is async tasks of `moonbitlang/async`. It leads a session of its own (setsid(2), through perl), with no controlling terminal, before `spawn` returns (from skeleton 38): a caller whose process group is killed as it ends, or whose terminal hangs up, as an agent's tool command is, does not end it.
- A runner that cannot be spawned, perl not on PATH or not executable, is refused `no_runner`, naming perl and that its fix is to put perl on PATH (from skeleton 41); the job queued for it is canceled, so no runner spawned later runs it unasked, and the command is run again.
