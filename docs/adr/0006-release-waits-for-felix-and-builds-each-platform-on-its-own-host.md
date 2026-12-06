# Release waits for Felix, and builds each platform on its own host

Release stays out of scope until Felix decides: Homebrew needs a public repository, and tide-cli's is private (`gh repo view sunfmin/tide-cli --json visibility` answers `PRIVATE`).

When it is decided, a Mac builds only macOS arm64. moon links each native binary with `$MOON_HOME/lib/libmoonbitrun.o`, which ships prebuilt (`file` answers `Mach-O 64-bit object arm64`), and its source is not in the toolchain. Linking moon's C output for `x86_64-linux-musl`, `aarch64-linux-musl`, `x86_64-windows-gnu` and `x86_64-macos` with `zig cc` failed on each, `undefined symbol: moonbit_runtime_init`. So each other platform builds on a host of its own, with moon installed there, unlike agent-cli's five platforms from one Mac.
