A tool is released by `packaging/release.sh`, the same script in every tool: factorium's `[cut]` runs it, never a person; its users install it by the lines this topic gives ("How a user installs a released tool"). macOS arm64 goes through Homebrew, signed by `sunfmin/homebrew-tap`; Linux (x86_64, arm64) and Windows (x86_64) go to the tool's own GitHub release, built on GitHub's runners by `.github/workflows/release.yml` when the cut's tag reaches origin.

## How a user installs a released tool

What a tool's README tells its users, by platform. tide-cli writes no installer: each line below is the home of the script it runs, so a README gives the line and links there, never copying the script.

- macOS arm64: `brew install sunfmin/tap/<name>`, the formula `sunfmin/homebrew-tap` signs.
- Linux, and Windows from GitHub: the archive for the platform from the tool's own GitHub release `vX.Y.Z`, checked against its `SHA256SUMS`.
- Without GitHub (from China): AtomGit's `sunfminag/homebrew-tap` (https://atomgit.com/sunfminag/homebrew-tap) serves two installers as assets of its `latest` release. Neither names a version: each reads the newest release that `sunfmin/homebrew-tap` mirrored to AtomGit.
  - Windows, in PowerShell, one tool:

    ```powershell
    & ([scriptblock]::Create((irm https://atomgit.com/sunfminag/homebrew-tap/releases/download/latest/install.ps1))) <name>
    ```

    or every tool it knows, `irm https://atomgit.com/sunfminag/homebrew-tap/releases/download/latest/install.ps1 | iex`. It takes `sunfminag/<name>`'s newest release with a Windows archive, checks it against `SHA256SUMS`, puts `<name>.exe` in `%USERPROFILE%\.local\bin` and adds that to the user's `PATH`.
  - macOS: `curl -fsSL https://atomgit.com/sunfminag/homebrew-tap/releases/download/latest/install.sh | sh -s -- <name>`, the signed binary into `~/.local/bin`.

  Each installer knows only the tools it lists by name (`wxread` and `kith-and-kin` when this was written); any other name is refused. A new tool is added to that list in AtomGit's `sunfminag/homebrew-tap`, not in tide-cli or the tool.

## What a tool needs

- `packaging/release.sh`, which `tide-cli new` writes and `tide-cli upgrade` keeps. It is copied as it is: the tool's name is the last part of `name` in `moon.mod`. A tool with a release script of its own takes this one by deleting its own and running `tide-cli upgrade`.
- `.github/workflows/release.yml`, which `tide-cli new` writes and `tide-cli upgrade` keeps, copied as it is too. On a tag `vX.Y.Z` it runs `release.sh binary vX.Y.Z` on `ubuntu-24.04`, `ubuntu-24.04-arm` and `windows-2025`, and publishes `<name>-X.Y.Z-linux-x86_64.tar.gz`, `…-linux-arm64.tar.gz`, `…-windows-x86_64.zip` and `SHA256SUMS` as the release `vX.Y.Z`, through `release.sh publish`. A pull request that changes it or the script builds each and publishes nothing; `workflow_dispatch` with a tag publishes that tag again. `sunfmin/homebrew-tap` mirrors the release to atomgit.com.
- `[cut]` in `factorium.toml`, a seed, so a tool older than its release adds it by hand, as below.
- `description = "…"` in `moon.mod`: the formula's `desc`, the tool's name when there is none.
- Its repository at `github.com/sunfmin/<name>`: the cut pushes the tag there, and both the tap's workflow and its own build from it.

```toml
{const:CUT}
```

`tide-cli doctor` answers the script, the `[cut]` or the gate's `dry` missing, under its rule `release`.

## The script's modes

- `release.sh dry [<outdir>]`: what the gate runs ([gate](help:gate)): the cut's build at the development version, its formula checked, nothing published.
- `release.sh build <vX.Y.Z[-pre]> <outdir>`: the binary `<name>`, checked to be arm64 and to say that version, and the formula `<name>.rb`, its url and sha256 left for the tap to fill in. It signs nothing and needs no secret.
- `release.sh binary <vX.Y.Z[-pre]> <outdir>`: `build`'s binary alone, on any host moon runs on: `<name>` (`<name>.exe` on Windows), checked to say that version; no arch check, no formula. What the workflow runs on each runner.
- `release.sh cut <vX.Y.Z>`: `build`, then the tag pushed to origin, then the release workflow of `sunfmin/homebrew-tap` run on it and waited for: that workflow signs, notarizes and publishes. A run GitHub never started (it ended in failure, no runner given to any job and no step run) is dispatched again on the same tag. Any other red run fails the cut at once: one whose step ran, one cancelled, one with no job. Every red run's annotations are printed, the only reason there is for a job that never ran.
  - The wait is bounded: `RELEASE_WAIT_LIMIT` seconds from the cut's start, 2400 unless set, every run dispatched again within it. `[cut]`'s `limit` is longer, so the cut gives up by itself before factorium ends it.
  - What it asks GitHub, and what it undoes when it ends: "How the cut reads the tap's runs", below.
- `release.sh publish <vX.Y.Z> <dir>`: what the workflow's publish job runs. It writes `SHA256SUMS` of `<dir>`'s archives, uploads them to the release `vX.Y.Z` when it is there or makes it when it is not, then publishes it. A release left a draft (its tag taken away by a cut before this one deleted the release first) is published again: an upload leaves a draft a draft, and no other repository's token sees one, so `sunfmin/homebrew-tap`'s mirror would wait for it until the next cut ran out of time. Neither step makes a tag origin lacks (`--verify-tag`).
- `release.sh moon`: installs the moon `.moon-version` pins where `$HOME/.moon/bin` has none, for a CI runner.

## How the cut reads the tap's runs

Every call is `gh` on `sunfmin/homebrew-tap`, in this order:

1. `gh workflow run release.yml -f repo=<name> -f tag=<tag> -f archs=arm64` dispatches a run.
2. `gh run list --workflow release.yml --event workflow_dispatch --json databaseId,displayTitle` finds it: the newest run titled `<name> <tag>` other than the one newest before the dispatch, asked again every 5 seconds while there is none.
3. `gh run view <run> --json status,conclusion` every 15 seconds, until `completed`.
4. On a red run, `gh api repos/sunfmin/homebrew-tap/actions/runs/<run>/jobs` reads each job's `id`, `runner_id` and how many `steps` it ran. A job with `runner_id` 0 (or none) and no step was never given a runner; a run all of whose jobs are so, ended `failure`, was never started. The jobs are taken only from a read that succeeded: a failing `gh api` prints the error's body on stdout, so the read is tried 5 times, 5 seconds apart, and gives no jobs when none succeeds, which is not a run never started.
5. `gh api repos/sunfmin/homebrew-tap/check-runs/<job>/annotations` gives each job's annotations, and `gh run view <run> --log-failed` the failed steps' log, both printed on stderr.

A failing `gh run list` or `gh run view` is asked again within the limit. A cut that ends early runs `gh run cancel <run>` on a run not yet completed. A cut that fails takes away a tag it pushed (`git push origin :refs/tags/<tag>`), after deleting the tool's GitHub release that tag's push made (`gh release delete <tag> -R sunfmin/<name> --yes`, when `gh release view` finds one): left, GitHub would turn it into a draft once its tag is gone, which `sunfmin/homebrew-tap`'s mirror waits on when the next cut pushes the tag again. A green one leaves it, as factorium tags that same commit after the cut, so the tag reaches origin once and runs the tool's release workflow once. A tag origin holds already on `HEAD` is left, and one on another commit fails the cut before any dispatch.

## Trying a cut with nothing published

`cut` reads no file but the repository's and runs every program from `PATH`, which the script starts with `$HOME/.moon/bin`. So a cut runs with nothing published when, with `HOME` a scratch directory, `$HOME/.moon/bin` holds stand-ins: `moon` (its `build` writing a `main.exe` that says `<name> $RELEASE_VERSION`), `gh` answering the calls above, `lipo` printing `arm64`, `ruby` that exits 0, and `date` and `sleep` sharing a clock file so the wait takes no real time; and the repository (`packaging/release.sh`, `scripts/version.sh`, `.moon-version`, `moon.mod`, one commit) has as `origin` a bare repository beside it. tide-cli's own `cmd/main/release_wbtest.mbt` is that harness, its `gh` stand-in playing a run green, red, never given a runner, cancelled or without jobs; copy its stand-ins rather than write new ones.

## The version

A release's version is its tag's: `build` stamps it, and `moon.mod` is not edited. Any other build says `X.Y.Z+<commits>.g<commit>[.dirty]`, `X.Y.Z` from `moon.mod` ([every-tool](help:every-tool)).

## The toolchain, and installing it by hand

The toolchain has two names. `.moon-version` holds moon's, what `moon version` prints: `{const:MOON}`. MoonBit's installer at `cli.moonbitlang.com` takes moonc's, what `moonc -v` prints: `{const:MOONC}`, `MOONC` in the script. Given moon's (`0.1.…`) it finds nothing: `https://cli.moonbitlang.com/binaries/<version>/moonbit-<os>-<arch>.tar.gz` and `…/cores/core-<version>.tar.gz` answer 403, so encode `+` as `%2B` when asking them by hand.

To install it where the gate looks, `$HOME/.moon/bin`, on a host with none there, run `packaging/release.sh moon` in a tool's repository: it installs `MOONC`, runs `moon update`, and fails unless `moon version` says what `.moon-version` holds. By hand, on macOS or Linux, that is:

```sh
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s '{const:MOONC}'
```

(Windows: `install/powershell.ps1`, with `MOONBIT_INSTALL_VERSION` set to it.) The installer appends to the shell's rc files; the script gives it a `HOME` of its own to keep them as they are.

Moving `.moon-version` moves `MOONC` in the script too, the same toolchain by its compiler's version: `dry` fails while the two differ, and `tide-cli new` names a `$HOME/.moon/bin` whose `moon version` or `moonc -v` is not the pair.

A tool made by an older tide-cli moves to this pair, keeping every file it owns, in one change of its own:

1. Install the pair where its gate looks. `$HOME/.moon/bin` is every checkout's on the host, so while others there still pin the old pair, try the move under a scratch `HOME` whose `.moon` is the new toolchain (`MOON_HOME=<dir>` given to the installer) and every other entry a link to the real one.
2. `tide-cli upgrade`: it rewrites `packaging/release.sh`, `MOONC` among it, and each file still the skeleton's; a file the tool owns or edited under its header it leaves, naming it under `left`.
3. Write `.moon-version` as `tide-cli new <name> --dir <scratch>` writes it, a seed `upgrade` never writes: `{const:MOON}`.
4. Run the gate: `moon prove` and `--deny-warn` on the new compiler are part of the move.
