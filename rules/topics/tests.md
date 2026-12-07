A tool is tested by running its real binary against stand-ins for the CLIs it runs.

Test on every change, and before anything else when something is reported broken: then the diagnosis loop comes first ([diagnose](help:diagnose)).

## Where tests go

- `moon test --target native` runs them: a blackbox test of a package's public functions in a `_test.mbt` file, a whitebox test in a `_wbtest.mbt` file.
- Run one file by its path, `moon test --target native core/core_test.mbt`, and one test by adding `-f '<name>'`, a glob over the test's whole name, never a file's.
- A run that matches no test prints `Total tests: 0, passed: 0, failed: 0.` and exits 0: a red or a green counts only with its number of tests read.
- A test crosses the seam a caller crosses: a pure package's public functions, or the binary's arguments, stdout and exit code. One that reaches a private part, or breaks on a refactor that kept behaviour, tests past the interface: move it to the seam.
- Run the real binary, the one `moon build --target native` builds, with `@process.run` in an `async test`; assert its JSON and its exit code.
- An expected value comes from outside the code: a literal worked by hand, the spec's example, the other CLI's real output. Prefer `assert_eq` for a stable result; an `inspect` snapshot is refreshed by `moon test --update`, so read its diff as you would code. A `@quickcheck` property states a property (a round trip, an order, a bound); one that recomputes the answer the code's way passes by construction.
- A refusal has a test asserting its fix; a write, one that runs it twice, one that kills it midway, and, where it locks, one of many processes at once.
- With `serve`, the binary's tests run in the process and against one server on one store: no test counts on a store of its own, it writes values no other test writes, and reads back the ids it was answered.
- Where the tool can check something of its own repo (its README, its skill), a test checks it there.

## Stand-ins

- Stand in for each external CLI with a program placed first on `PATH`: a script, or a package of the module built as an executable. Its state is one JSON file; it records calls and injects failures.
- Stand-ins and real code share the same constants.
- That stand-in, a temp directory (`@fs.tmpdir`), and the clock and seed passed in are the only fakes; a package of your own runs as it is.
- A stand-in is as awkward as the real system where the tool depends on it: unique ids, pages, an order its docs do not promise. What the tool relies on (an order, a filter) it does itself in a pure package, and the stand-in serves out of order to prove it.
- A stand-in for a metered system carries a table of what each call costs, measured on the real system, in one place the tests and the docs both read, and each command's test asserts what it spent beside the calls it made.

## Fixtures

- A fixture git repo inside the source tree finds the enclosing repo and the user's config: its test sets `GIT_CEILING_DIRECTORIES` to the fixture's parent, `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`.

## Red, green, refactor

- One behaviour per cycle, a tracer bullet: one failing test at one seam, the least code that passes it, then the next. Tests written all ahead test a shape you imagined.
- Red is seen, not assumed: run it and read it fail on its own assertion, not on a compile error or a missing stand-in. Where the test or check already exists, break the code or its input once and watch that one go red, naming what you broke.
- Refactor only on green, with the tests as they are; the gate runs after.
