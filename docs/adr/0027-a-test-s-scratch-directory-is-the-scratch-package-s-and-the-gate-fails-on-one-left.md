# A test's scratch directory is the scratch package's, and the gate fails on one left

On 2026-12-14 a tide tool's tests (tide-xcode's) had left about 13,700 scratch directories, 700–850 GiB, in `/private/tmp`, where `@fs.tmpdir` makes them on macOS whatever `$TMPDIR` says: the host's disk filled and no worker started.

So a package, `scratch`, is the one maker: `with_dir(name, body)` makes `~/.cache/<prefix>scratch/<prefix><name>.<pid>.<random>` and removes it, git's read-only objects with it (`rm -rf`, as Windows needs), when `body` returns, raises or is cancelled; `dir` and `remove` serve what outlives a block, the scripts' bench.

Its `prefix` is one line of `scratch/scratch.mbt`, `"tide-cli-"`, which `new` writes as the tool's name and a dash. `scripts/scratch-left.sh` reads that line, and the gate lists those there before `slimfit check` and fails after it naming each new one whose maker (the pid in its name) has ended.

A test that is killed runs no `defer`. So the gate, tide-cli's and a tool's, sweeps each whose maker has ended before its list and as it ends, green, red or by a signal, and `[idle] tasks` as it ends, since `slimfit next --sample` runs mutants.

A limit's SIGKILL comes 2 s after its SIGTERM, which removing them one by one outlasted on a loaded host. So the sweep first renames them all out of where they are made, into the checkout's `_build/scratch-left`, and only then removes them; what one cut short leaves there, the next removes. On another file system, where a rename is a copy, it removes them in place.

No sweep as a run ends can be relied on, so `dir` makes them in a directory of the tool's own that holds nothing else, `${XDG_CACHE_HOME:-~/.cache}/<prefix>scratch` (on Windows, in the user's temporary directory): what a killed run leaves is out of the `/tmp` every program shares, and the next gate's first sweep removes it.

Skeleton 29's `$TMPDIR` made each link there slow: macOS's `dsymutil` reads each directory above its output whole, 1.54 to 3.71 s with 850,000 entries there, 0.04 s under the user's caches (2026-12-16).

The prefix alone proves no maker (tide-xcode's acceptance tests had live directories that start with it), so the script lists, and the sweep removes, only a name that states its maker's pid.

tide-cli's tests, the capabilities' runtimes copied into tools, and the skeleton's tests all make theirs through it; the package and the script are skeleton files, so `upgrade` brings both to a tool, and a tool that added only this step to its gate (tide-xcode) can take the skeleton's `gate.sh` back.

## Considered Options

- **`~/Library/Caches` on macOS**: as fast, but package, script and tests would each ask the system's name.
- **Remove each test's directory where it is made, as before**: what leaked; nothing tells a suite that leaks from one that does not.
- **Point `$TMPDIR` at a directory the gate empties**: a test run by hand, or slimfit's at idle, is under no gate.
- **Fail on any `/tmp/<prefix>*` after the tests**: red on a run beside this one still holding its own.
