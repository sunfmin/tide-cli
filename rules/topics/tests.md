## In MoonBit

- `moon test --target native` runs them: a blackbox test of a package's public functions in a `_test.mbt` file, a whitebox test in a `_wbtest.mbt` file.
- Run one file by its path, `moon test --target native core/core_test.mbt`, and one test by adding `-f '<name>'`, a glob over the test's whole name, never a file's.
- A run that matches no test prints `Total tests: 0, passed: 0, failed: 0.` and exits 0: a red or a green counts only with its number of tests read.
- The real binary is the one `moon build --target native cmd/main` builds: its path ends the line of stdout that ends in `main.exe`. An `async test` runs it with `@process.run(exe, args, stdout=Collect, stderr=Collect)`, which does not raise on a non-zero exit, and reads `exit_code`, `stdout_text()` and `stderr_text()`. `cmd/main/main_wbtest.mbt`, which `tide-cli new` writes, has both as `binary()` and `run(args)`. The binary itself exits non-zero with `@env.exit(code)`.
- Prefer `assert_eq` for a stable result; an `inspect` snapshot is refreshed by `moon test --update`, so read its diff as you would code. A property test is a `@quickcheck` property.
- A stand-in may be a package of the module built as an executable. A test's scratch directory is `@scratch.with_dir`'s, never a bare `@fs.tmpdir`, which nothing removes ([gate](help:gate)).
- What runs at once (two processes on one store, a lease) is simulated and modelled under truefit: `truefit sim --help` and `truefit model --help` hold the form of each, its `truefit.toml` and its trace. In MoonBit the simulation is an executable package that takes the seed as its argument, `moon run --target native sim -- <seed>`, and runs the tool's own code against a stand-in store.
- In a pure package the red may be a contract `moon prove` refuses ([prove](help:prove)).
