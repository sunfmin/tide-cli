# Linux builds on GitHub's runners; Windows waits for its tests; Intel macOS has no moon

ADR 0006 left each platform beside macOS arm64 to "a host of its own with moon installed there". The repository is public, so GitHub's hosted runners are such hosts at no cost. `.github/workflows/platforms.yml`, run on `workflow_dispatch` and on pushes to `main`, builds tide-cli on `ubuntu-24.04`, `ubuntu-24.04-arm` and `windows-2025`. It publishes nothing; adding platforms to a release is Felix's decision.

Each runner installs the pinned moon with `packaging/release.sh moon`, puts `postgresql` on `PATH`, runs `moon test --target native`, the release build, the binary's `--version`, `tide-cli new` and that tool's tests, and keeps the binary 7 days.

- **Linux**: the first `main` run, 47686022170, failed 19 of 138 tests: `initdb` off `PATH`, the fits (macOS only) and `lipo`. With postgresql on `PATH` and those tests stopping short where the fits do not run, Linux passes, in 47694747484 too.
- **Windows x86_64**: 58 of 142 failed in 47687944582; 15 in 47694747484, the first `main` run after the fixes below, where build, `--version` and `new` did not run. Its two causes are the next fix's, which decides, and records here, whether stdout is the same bytes on every host:
  - `cmd/main/upgrade_wbtest.mbt` removes a root holding git's objects with `@fs.remove`: `@fs.remove(): "18339cc2f9012915639b9f965f9b6b390b4af7": Access is denied.`
  - `println` writes help with `\r\n`: ``-"# `tide-cli`\r\n\r\nHow every …`` against ``+"# `tide-cli`\n\nHow every …``.

On Windows `@process.run` adds `.exe` and lets `CreateProcess` search `PATH`, reading no `PATHEXT`: `GITHUB_PATH` gets moon's and `$PGBIN`'s directories in Windows' form, tests start `sh` from `PATH`, and one that cannot start a program names it and `PATH`. `pg_ctl start` writes to a file, as its server inherits its handles. `.gitattributes` keeps LF, as tests compare the skill and `moon.mod` with what the code writes. Tests write the version stamp to a file, remove git's read-only objects with `rm -rf`, take `C:\` paths as absolute, and expect no SIGPIPE.

Intel macOS has no moon: cli.moonbitlang.com answers 403 for `moonbit-darwin-x86_64.tar.gz` at the pinned moonc, `latest` and `nightly`, and its installer refuses every Darwin but arm64.

A release would follow agent-cli (`agent-cli help release`): binaries from the workflow's run on the tag, a `.tar.gz` per Linux in the Homebrew formula, which loses `depends_on arch: :arm64` and `:macos`, and a `.zip` for Windows through `sunfmin/scoop-bucket`.

## Considered Options

- **Cross-linking from the Mac**: `libmoonbitrun.o` is arm64 Mach-O only (ADR 0006).
- **A runner for Intel macOS, `macos-15-intel`**: there is no moon to install on it.
