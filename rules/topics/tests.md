## In MoonBit

- `moon test --target native` runs them: a blackbox test of a package's public functions in a `_test.mbt` file, a whitebox test in a `_wbtest.mbt` file.
- Run one file by its path, `moon test --target native core/core_test.mbt`, and one test by adding `-f '<name>'`, a glob over the test's whole name, never a file's.
- A run that matches no test prints `Total tests: 0, passed: 0, failed: 0.` and exits 0: a red or a green counts only with its number of tests read.
- The real binary is the one `moon build --target native` builds, run with `@process.run` in an `async test`.
- Prefer `assert_eq` for a stable result; an `inspect` snapshot is refreshed by `moon test --update`, so read its diff as you would code. A property test is a `@quickcheck` property.
- A stand-in may be a package of the module built as an executable. The temp directory is `@fs.tmpdir`.
- In a pure package the red may be a contract `moon prove` refuses ([prove](help:prove)).
