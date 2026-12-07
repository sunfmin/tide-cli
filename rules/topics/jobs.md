## In MoonBit

`tide-cli add jobs` adds the capability to a tool `tide-cli new` made, with `db` and `stream`, which it needs: the runtime `jobs/`, the queue, the runner, its lease and its steps, with its tests; and `tick`, the example job, for the tool's own to replace. A job command's code runs each step through `job.step` and emits through `job.emit`.

- A runner is a process spawned detached with `moonbitlang/async`'s `process`, and its work is async tasks of `moonbitlang/async`: where the rules above say never an async runtime, that is agent-cli's own runtime.
