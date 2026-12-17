# The gate ends every process its run started

On 2026-12-18 a landing gate of tide-xcode that factorium ended (TERM, then KILL, to the gate's session) left builds running that wrote 2006 files into the removed landing worktree 19 s later, and factorium's next checkout there failed (tide-xcode#393). A test's helper had started a process with `setsid`, out of the gate's session, and Swift Build starts each compiler in a process group and an environment of its own, so a `swift-build` ended by a signal leaves its compilers running.

So the gate, tide-cli's and a tool's, ends every process its run started before it returns, green, red or ended by a signal: `scripts/procs-left.sh`, a skeleton file beside `scripts/scratch-left.sh`, run from the gate's EXIT trap before the scratch sweep. A process is the run's when its environment holds the gate's `TIDE_CLI_SCRATCH`, when it descends from the gate or from one of the run's, or when it is an orphan whose command names the checkout; each is stopped before any is killed, and they are listed again until none is found.

A gate ended by SIGKILL runs no trap, so the gate starts a watcher in a session of its own that runs the same every 0.25 s for 5 s once the gate has ended; a gate that returns ends it.

## Considered Options

- **End the gate's process group or session**: what factorium already does, and what missed them.
- **Each test ends what it starts**: a test killed runs no `defer`, and a build tool's compilers are not the test's to name.
