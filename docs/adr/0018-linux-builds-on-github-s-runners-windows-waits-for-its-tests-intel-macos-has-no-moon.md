# Linux builds on GitHub's runners; Windows waits for its tests; Intel macOS has no moon

ADR 0006 left each platform beside macOS arm64 to "a host of its own with moon installed there". The repository is public, so GitHub's hosted runners are such hosts at no cost. `.github/workflows/platforms.yml`, run on `workflow_dispatch` and on pushes to `main`, builds tide-cli on `ubuntu-24.04` (Linux x86_64) and `ubuntu-24.04-arm` (Linux arm64). It publishes nothing; adding platforms to a release is Felix's decision.

On each runner it installs the moon `.moon-version` pins with `packaging/release.sh moon`, puts Ubuntu's `postgresql` on `PATH` for `postgres/`'s tests, runs `moon test --target native` and the release build, then the binary's `--version`, `tide-cli new` and that tool's own tests. The binary is kept as a workflow artifact for 7 days.

The first run on `main`, 47686022170, passed on no platform. moon installed and compiled on each; every failure was in tide-cli's tests.

- **Linux**: 19 of 138 tests failed, the same on both. Eight are `postgres/`'s, whose `initdb` is off `PATH`. Ten set up a new tool's fits or run its gate, and the fits ship for macOS only. One asks `lipo`. So the workflow puts postgresql on `PATH`, and where the fits do not run those tests stop short of them. The workflow's steps in an `ubuntu:24.04` container on Linux arm64 then pass: 142 of 142 tests in 9 s, build 11 s, the new tool's 9 tests in 2 s.
- **Windows x86_64**: 57 of 138 tests failed, 58 of 142 in the second run, 47687944582, though moon ran. The first `main` run after the fixes below, 47694747484, passed on both Linux and failed 15 tests on Windows, whose two causes are below; build, `--version` and `tide-cli new` did not run there.

On Windows `@process.run` adds `.exe` and lets `CreateProcess` search `PATH`, reading no `PATHEXT`. So `GITHUB_PATH` gets moon's and `$PGBIN`'s directories in Windows' form, the tests start `sh` from `PATH`, not `/bin/sh`, and a test that cannot start a program names it and `PATH`. `pg_ctl start` writes to a file, as the server it starts inherits its handles.

In 47694747484 moon and `main.exe` started and no test failed on a write to a closed pipe. Two causes remain, each the next fix's:

- 13 tests of `cmd/main/upgrade_wbtest.mbt` remove their root, which holds the new tool's git repository, with `@fs.remove`: `failed: @fs.remove(): "18339cc2f9012915639b9f965f9b6b390b4af7": Access is denied.`
- The binary's help reaches `cmd/main/main_wbtest.mbt` with `\r\n` for the manual's `\n`, as `println` on Windows' stdout writes: ``-"# `tide-cli`\r\n\r\nHow every command-line tool …`` against ``+"# `tide-cli`\n\nHow every command-line tool …``. The fix decides, and records here, whether stdout is the same bytes on every host or the tests read help with line ends normalised.

`.gitattributes` checks every text file out with LF, as the tests compare the committed skill and `moon.mod` with what the code writes. The tests write the version stamp to a file, not `/dev/stdout`, remove git's read-only objects with `rm -rf`, take `C:\` paths as absolute, and expect no SIGPIPE.

Intel macOS has no moon: cli.moonbitlang.com answers 403 for `moonbit-darwin-x86_64.tar.gz` at the pinned moonc (`1.0.0-rc1+3c0520448`), `latest` and `nightly`, and its Unix installer refuses every Darwin but arm64.

A release for the platforms that pass would follow agent-cli (`agent-cli help release`): the cut takes each binary from the workflow's run on its tag, a `.tar.gz` per Linux into the same Homebrew formula, which loses `depends_on arch: :arm64` and `depends_on :macos`, and a `.zip` for Windows through `sunfmin/scoop-bucket`.

## Considered Options

- **Cross-linking from the Mac**: `libmoonbitrun.o` is arm64 Mach-O only (ADR 0006).
- **A runner for Intel macOS, `macos-15-intel`**: there is no moon to install on it.
