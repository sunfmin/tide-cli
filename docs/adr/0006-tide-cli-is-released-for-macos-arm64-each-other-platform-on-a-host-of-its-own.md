# tide-cli is released for macOS arm64; each other platform on a host of its own

Felix decided on 2026-12-06 to release tide-cli, its repository now public (`gh repo view sunfmin/tide-cli --json visibility` answers `PUBLIC`), and macOS arm64 first. Its macOS build is for arm64 only, and goes through sunfmin/homebrew-tap as the other sunfmin tools do: `packaging/release.sh build` makes the binary and its formula, and the tap's release workflow, run with `archs=arm64`, signs, notarizes and publishes them. The formula carries `depends_on arch: :arm64`.

A Mac builds no other platform. moon links each native binary with `$MOON_HOME/lib/libmoonbitrun.o`, which ships prebuilt (`file` answers `Mach-O 64-bit object arm64`), and its source is not in the toolchain. Linking moon's C output for `x86_64-linux-musl`, `aarch64-linux-musl`, `x86_64-windows-gnu` and `x86_64-macos` with `zig cc` failed on each, `undefined symbol: moonbit_runtime_init`. So Linux, Windows and Intel macOS each wait for a host of their own with moon installed there, unlike agent-cli's five platforms from one Mac.

Those hosts are GitHub's runners, for the platforms beside macOS arm64: which build and pass there, and which wait and why, is ADR 0018. Since 2026-12-11 every version is released for them too, as the tool's own GitHub release beside the tap's signed build (ADR 0019).

A release's binary says its tag's version: `release.sh build`, and `release.sh binary` on each runner of ADR 0018, set `RELEASE_VERSION`, which `scripts/version.sh` stamps in place of the development form; `moon.mod` is not edited. The tap's runner has no moon, so `build` installs the one `.moon-version` pins. The gate runs `release.sh dry`, the same build, so it checks what a cut releases.

## Considered Options

- **A universal binary, its x86_64 half built elsewhere**: there is no x86_64 build.
- **Publishing outside the tap**: a second signing path beside the tap's, the one place that signs. The Linux and Windows archives of ADR 0019 are published outside it, unsigned: no platform but macOS asks for a signature.
