# tide-cli is released for macOS arm64; each other platform on a host of its own

Superseded in part by ADR 0033 for release checks and ADR 0021 for toolchain selection.

On 2026-12-06 tide-cli began releasing on macOS. Its macOS build is for arm64 only. `packaging/release.sh build` makes the binary and its formula. The tap's release workflow, run with `archs=arm64`, signs, notarizes and publishes them. The formula's `on_macos` block carries `depends_on arch: :arm64` and `depends_on macos: :sonoma`.

A Mac builds no other platform. moon links each native binary with `$MOON_HOME/lib/libmoonbitrun.o`, which ships prebuilt (`file` answers `Mach-O 64-bit object arm64`), and its source is not in the toolchain. Linking moon's C output for `x86_64-linux-musl`, `aarch64-linux-musl`, `x86_64-windows-gnu` and `x86_64-macos` with `zig cc` failed on each, `undefined symbol: moonbit_runtime_init`. So Linux, Windows and Intel macOS each wait for a host of their own with moon installed there, unlike agent-cli's five platforms from one Mac.

Those hosts are GitHub's runners, for the platforms beside macOS arm64: which build and pass there, and which wait and why, is ADR 0018. Since 2026-12-11 every version is released for them too, as the tool's own GitHub release beside the tap's signed build (ADR 0019).

A release's binary says its tag's version. `release.sh build` and each runner's `release.sh binary` set `RELEASE_VERSION`, which `scripts/version.sh` stamps in place of the development form. The build leaves `moon.mod` unchanged.

Since skeleton 60, the Mac binary requires macOS 14 or later on arm64. `build` and `dry` share a separate MoonBit cache and check both the minimum and the imports. A runtime object built for macOS 26 can still import `posix_spawn_file_actions_addchdir` when the linker reports `minos 14.0`.

## Considered Options

- **A universal binary, its x86_64 half built elsewhere**: there is no x86_64 build.
- **Publishing outside the tap**: a second signing path beside the tap's, the one place that signs. The Linux and Windows archives of ADR 0019 are published outside it, unsigned: no platform but macOS asks for a signature.
