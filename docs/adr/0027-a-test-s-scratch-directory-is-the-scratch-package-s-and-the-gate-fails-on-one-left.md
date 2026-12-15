# A test's scratch directory is the scratch package's, and the gate fails on one left

On 2026-12-14 a tide tool's tests (tide-xcode's) had left about 13,700 scratch directories in `/private/tmp`, 54–63 MiB each, some 700–850 GiB: the host's disk fell under factorium's floor and no worker started. Each test made its directory with `@fs.tmpdir(prefix=…)`, which MoonBit's runtime puts in `/tmp/` on macOS whatever `$TMPDIR` says and nothing removes, and the suite never removed it. tide-cli's own tests made theirs the same way, each removing it by a `defer` of its own, and `/tmp` held 27 `tide-cli-new-.*` its runs had left; every tool `new` makes inherited the pattern.

So a package, `scratch`, is the one maker: `with_dir(name, body)` makes `/tmp/<prefix><name>.<pid>.<random>` and removes it, git's read-only objects with it (`rm -rf`, as Windows needs), when `body` returns, raises or is cancelled; `dir` and `remove` serve what outlives a block, the scripts' bench.

Its `prefix` is one line of `scratch/scratch.mbt`, `"tide-cli-"`, which `new` writes as the tool's name and a dash. `scripts/scratch-left.sh` reads that line, and the gate lists `/tmp/<prefix>*` before `slimfit check` and fails after it naming each new one whose maker (the pid in its name) has ended; one whose maker still runs is a run beside this one.

A test that is killed runs no `defer`: tide-xcode had 1521 directories whose maker had ended, 34 GiB, on 2026-12-15. So the gate, tide-cli's and a tool's, sweeps each whose maker has ended before its list and as it ends, green, red or by a signal, and `[idle] tasks` as it ends, since `slimfit next --sample` runs mutants.

A limit's SIGKILL comes 2 s after its SIGTERM. On 2026-12-15 the slow gate, ended at its limit on a host at load 189, left two directories, 234 MiB, though its sweep runs at SIGTERM: removing them one by one outlasted the 2 s. So the sweep first renames them all out of `/tmp`, into the checkout's `_build/scratch-left`, and only then removes them; what one cut short leaves there, the next removes. Where `/tmp` is another file system a rename is a copy, so there it removes them in place.

tide-cli's tests, the capabilities' runtimes copied into tools, and the skeleton's tests all make theirs through it; the package and the script are skeleton files, so `upgrade` brings both to a tool, and a tool that added only this step to its gate (tide-xcode) can take the skeleton's `gate.sh` back.

## Considered Options

- **Remove each test's directory where it is made, as before**: what leaked; nothing tells a suite that leaks from one that does not.
- **Point `$TMPDIR` at a directory the gate empties**: MoonBit's `tmpdir` reads no `$TMPDIR` on macOS.
- **Fail on any `/tmp/<prefix>*` after the tests**: red on a run beside this one, a gate or a worker's test, still holding its own.
