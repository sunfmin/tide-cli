# A test's scratch directory is the scratch package's, and the gate fails on one left

On 2026-12-14 a tide tool's tests (tide-xcode's) had left about 13,700 scratch directories in `/private/tmp`, some 700–850 GiB: the host's disk filled and no worker started. `@fs.tmpdir` made them, on macOS in `/tmp` whatever `$TMPDIR` says, as it did for tide-cli and its tools.

So a package, `scratch`, is the one maker: `with_dir(name, body)` makes `$TMPDIR/<prefix><name>.<pid>.<random>` and removes it, git's read-only objects with it (`rm -rf`, as Windows needs), when `body` returns, raises or is cancelled; `dir` and `remove` serve what outlives a block, the scripts' bench.

Its `prefix` is one line of `scratch/scratch.mbt`, `"tide-cli-"`, which `new` writes as the tool's name and a dash. `scripts/scratch-left.sh` reads that line, and the gate lists `$TMPDIR/<prefix>*` before `slimfit check` and fails after it naming each new one whose maker (the pid in its name) has ended.

A test that is killed runs no `defer`: tide-xcode had 1521 directories whose maker had ended, 34 GiB, on 2026-12-15. So the gate, tide-cli's and a tool's, sweeps each whose maker has ended before its list and as it ends, green, red or by a signal, and `[idle] tasks` as it ends, since `slimfit next --sample` runs mutants.

A limit's SIGKILL comes 2 s after its SIGTERM, which removing them one by one outlasted on a loaded host (two left, 234 MiB, on 2026-12-15). So the sweep first renames them all out of `$TMPDIR`, into the checkout's `_build/scratch-left`, and only then removes them; what one cut short leaves there, the next removes. Where `$TMPDIR` is another file system a rename is a copy, so there it removes them in place.

They were made in `/tmp` until a cancelled gate of tide-xcode left 4 there: replaying it, a directory its sweep had taken was back a second later in 1 of 7 runs, and a SIGKILL runs no trap. No sweep as a run ends can be relied on, so `dir` makes them in `$TMPDIR`, the user's own, by a shell's `mktemp` (on Windows `@fs.tmpdir` does): what a killed run leaves is out of the `/tmp` every program shares, and the next gate's first sweep removes it.

`$TMPDIR` holds other things that start with a tool's name (tide-xcode's acceptance tests had live ones there), so the script lists, and the sweep removes, only a name that states its maker's pid.

tide-cli's tests, the capabilities' runtimes copied into tools, and the skeleton's tests all make theirs through it; the package and the script are skeleton files, so `upgrade` brings both to a tool, and a tool that added only this step to its gate (tide-xcode) can take the skeleton's `gate.sh` back.

## Considered Options

- **Remove each test's directory where it is made, as before**: what leaked; nothing tells a suite that leaks from one that does not.
- **Point `$TMPDIR` at a directory the gate empties**: a test run by hand, or slimfit's at idle, is under no gate.
- **Fail on any `/tmp/<prefix>*` after the tests**: red on a run beside this one, a gate or a worker's test, still holding its own.
