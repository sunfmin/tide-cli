# Linux and Windows build on GitHub's runners; Intel macOS has no moon

ADR 0006 left each platform beside macOS arm64 to "a host of its own with moon installed there". The repository is public, so GitHub's hosted runners are such hosts at no cost. `.github/workflows/platforms.yml`, run on `workflow_dispatch` and on pushes to `main`, builds tide-cli on `ubuntu-24.04` (Linux x86_64), `ubuntu-24.04-arm` (Linux arm64) and `windows-2025` (Windows x86_64). It publishes nothing: no release, no tag, no tap change, and adding platforms to a release is Felix's decision.

On each runner it installs the moon `.moon-version` pins with `packaging/release.sh moon`, the same install `build` does (moon's PowerShell installer on Windows), runs `moon test --target native` and the release build, then runs the binary's `--version`, `tide-cli new` into a temporary directory and that tool's own `moon test --target native`. The binary is kept as a workflow artifact for 7 days.

Intel macOS is left out of the matrix because moon ships nothing for it. cli.moonbitlang.com serves `moonbit-linux-x86_64.tar.gz`, `moonbit-linux-aarch64.tar.gz` and `moonbit-windows-x86_64.zip` for the pinned moonc (`1.0.0-rc1+3c0520448`). It answers 403 for `moonbit-darwin-x86_64.tar.gz`, at that version and at `latest` and `nightly` alike. Its Unix installer also refuses every Darwin but arm64.

Pending: the platforms have not run yet. The workflow first runs once it is on GitHub. Its run id, and which platforms pass, go here, and a platform that fails leaves the matrix with what moon answered.

A release for the platforms that pass would need what agent-cli has (`agent-cli help release`). The cut runs the workflow on its tag and takes each binary from its run. It publishes one archive per platform on the tag's GitHub release, beside the tap's signed macOS binary: a `.tar.gz` for each Linux, a `.zip` for Windows. The Linux archives go into the same Homebrew formula, which loses `depends_on arch: :arm64`, `depends_on :macos`. Windows goes through `sunfmin/scoop-bucket`, its manifest generated from the archive's url and hash.

## Considered Options

- **Cross-linking from the Mac**: `libmoonbitrun.o` is arm64 Mach-O only (ADR 0006).
- **A runner for Intel macOS, `macos-15-intel`**: there is no moon to install on it.
