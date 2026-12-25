Factorium's `[cut]` runs `packaging/release.sh`, the same script in every tool. When the cut's tag reaches origin, `.github/workflows/release.yml` builds Linux (x86_64, arm64) and Windows (x86_64) archives for the tool's GitHub release. `sunfmin/homebrew-tap` signs and notarizes the macOS arm64 build and checks the Linux archives against that release's `SHA256SUMS` before publishing one formula for both systems.

## How a user installs a released tool

What a tool's README tells its users, by platform. tide-cli writes no installer: each line below is the home of the script it runs, so a README gives the line and links there, never copying the script.

- On Linux (x86_64, arm64) and macOS arm64, run `brew install sunfmin/tap/<name>`. Linux requires a formula published with the multi-platform template from skeleton 39 or later, or one updated by hand.
- On Linux or Windows x64, download the archive for the platform from the tool's own GitHub release `vX.Y.Z` and check it against `SHA256SUMS`.
- For tide-cli on Windows, run `scoop bucket add sunfmin https://github.com/sunfmin/scoop-bucket` once, then `scoop install sunfmin/tide-cli`. Windows 11 on ARM runs the x64 build through emulation. Other tools need their own Scoop manifest.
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
- `.github/workflows/release.yml`, which `tide-cli new` writes and `tide-cli upgrade` keeps, copied as it is too. On a tag `vX.Y.Z` it runs `release.sh binary vX.Y.Z` on `ubuntu-24.04`, `ubuntu-24.04-arm` and `windows-2025`, and publishes `<name>-X.Y.Z-linux-x86_64.tar.gz`, `…-linux-arm64.tar.gz`, `…-windows-x86_64.zip` and `SHA256SUMS` as the release `vX.Y.Z`, through `release.sh publish`. Its steps write only under `_build/archives`, so a tool may have a package of any name (from skeleton 43). A pull request that changes it or the script builds each and publishes nothing; `workflow_dispatch` with a tag publishes that tag again. `sunfmin/homebrew-tap` mirrors the release to atomgit.com.
- `[cut]` in `factorium.toml`, a seed, so a tool older than its release adds it by hand, as below.
- `description = "…"` in `moon.mod`: the formula's `desc`, as `tide-cli new --description` wrote it. The release checks it (below, "The formula's desc and its agent lines").
- `skills/<name>/SKILL.md`, which `tide-cli new` writes: a tool that has it is an agent's, and its formula says so (below).
- Its repository at `github.com/sunfmin/<name>`: the cut pushes the tag there, and both the tap's workflow and its own build from it.

```toml
{const:CUT}
```

`tide-cli doctor` answers the script, the `[cut]` or the gate's `dry` missing, under its rule `release`.

## The cut's two halves

A cut is two modes of `packaging/release.sh`, run one after the other in one tree at the same commit: `prepare <vX.Y.Z>` is all of it that uses the host, the build at the tag's version; `wait <vX.Y.Z>` builds nothing: it pushes the tag, runs the tap's release workflow on it and waits for that run. `[cut]` runs `prepare` as its step and `wait` as its `wait`, as above. A step holds factorium's heavy queue and is ended by its hold bound, so a cut that waited for GitHub in one (a run queued 15 minutes for a macOS runner, as GitHub at times leaves it) held up everything queued behind it, another cut, and the swap of factorium's daemon to a newer version, among it; `wait` is in no queue, and only its limit ends it (`factorium help factorium-toml`). `cut <vX.Y.Z>` runs both in one process, for a release by hand and for a `factorium.toml` from before the two.

A tool made before skeleton 33 moves there in one change of its own:

1. `tide-cli upgrade`, which rewrites `packaging/release.sh` while it is the skeleton's, giving it both modes.
2. In `factorium.toml`, a seed `upgrade` never writes, `[cut]`'s step `packaging/release.sh cut $FACTORIUM_VERSION` becomes the two lines above, `steps` running `prepare` and `wait` the new key; `tide-cli doctor` names a `[cut]` still running `cut` with no `wait`, under `release`. A step that must follow the release, as tide-xcode's `scripts/qa-trial-next.sh --cut $FACTORIUM_VERSION` filing the trial of the version just published, cannot stay in `steps`, which all run before `wait`: it goes into `wait` after the release, `wait = "packaging/release.sh wait $FACTORIUM_VERSION && scripts/qa-trial-next.sh --cut $FACTORIUM_VERSION"`, and does there no work of the host's (no build, no test suite). A step that must come before the tag stays in `steps`, before or after `prepare`.
3. A factorium from before the key refuses the whole `factorium.toml`: write `wait` once `factorium help factorium-toml` names it on every host that cuts the tool.

A tool whose `release.sh` is its own (dockhand's) does the same in its own words: a mode for the host's part run as the step, one for the wait run as `wait`, and on TERM the tag and the run left together or taken back together, as below.

## The formula's desc and its agent lines

`build`, and so `dry` and `cut`, checks both before it builds anything, and refuses, exit 1, naming the rule broken.

- The desc, `moon.mod`'s `description`, is one English sentence of what the tool does for an agent. It is refused when it is empty, longer than 80 characters (Homebrew's `MAX_DESC_LENGTH`), starts with the tool's name (in any case), contains `binary` or `parses a command` (how the tool is made, not what it does), or ends with a period. `tide-cli`'s own: `Rules and generator for MoonBit CLIs whose help is the manual agents read first`.
- A tool whose repository holds `skills/<name>/SKILL.md` is an agent's. Its formula's first lines inside the class are `# audience: agent`, then `# agent-when: <text>`, the text being the skill's front-matter `description` on one line (folded lines joined, quotes taken off): the skill is its one home, the formula a copy each release writes. A skill whose description does not begin with `Use when` is refused: an agent chooses the tool by when to reach for it, and the desc's 80 characters cannot hold that. A tool with no skill gets neither line.

A tool made before skeleton 24 adopts these checks in one change of its own:

1. `tide-cli upgrade`, which rewrites `packaging/release.sh` while it is the skeleton's (a release script the tool owns: delete it, then `tide-cli upgrade`).
2. Write `moon.mod`'s `description` to the rules above: in place of the skeleton's old `(the skeleton's stock description)`, or none, say what the tool does.
3. Keep `skills/<name>/SKILL.md`, its description beginning `Use when`, for a tool an agent uses; a tool with none that is an agent's writes one as `tide-cli new` does.
4. Run `packaging/release.sh dry <scratch>`, a directory outside the repository: `<scratch>/<name>.rb` carries the agent lines exactly when the skill is there. Then run the gate.

## The script's modes

- `release.sh dry [<outdir>]`: what the gate runs ([gate](help:gate)): the cut's build at the development version, its formula checked, nothing published.
- `release.sh build <vX.Y.Z[-pre]> <outdir>` writes the binary `<name>`, checked to be arm64 and to say that version, and the formula `<name>.rb`. The tap fills in the signed macOS archive's URL and all three checksums. The local build needs no signing secret.
- `release.sh binary <vX.Y.Z[-pre]> <outdir>`: `build`'s binary alone, on any host moon runs on: `<name>` (`<name>.exe` on Windows), checked to say that version; no arch check, no formula. What the workflow runs on each runner.
- `release.sh prepare <vX.Y.Z>`: `build` at that version into a temporary directory, and `_build/cut/of` naming the tag and the commit, which `wait` reads. It tags and dispatches nothing.
- `release.sh wait <vX.Y.Z>`: refused, tagging nothing, unless `prepare` ran in this tree at this commit; then the tag pushed to origin, then the release workflow of `sunfmin/homebrew-tap` run on it and waited for: that workflow signs, notarizes and publishes. It builds nothing and resolves no toolchain. A run that lacked a runner (it ended in failure with a job GitHub gave no runner, which so ran no step, and no job that ran and failed) is dispatched again on the same tag, whole, while the limit leaves time: often the macOS job alone lacks one, beside jobs green or skipped. Any other red run fails the cut at once: one with a job that ran and failed, one cancelled, one with no job or only skipped ones. Every red run's annotations are printed, the only reason there is for a job that never ran.
  - The wait is bounded: `RELEASE_WAIT_LIMIT` seconds from `wait`'s start, 2400 unless set, every run dispatched again within it. `[cut]`'s `limit`, which bounds the step and the wait each from its own start, is longer, so the cut gives up by itself before factorium ends it.
  - It exits 75 (`EX_TEMPFAIL`) when the limit is up and all that was wrong is that GitHub gave no runner: the last run lacked one; or it is still going, a job of it waits for a runner and every job that had one is green; or a run before it lacked one, which took the time the run still going needed, and no job of that one has failed (the last two from skeleton 54). The run is cancelled and the tag taken away first, as on any failure. factorium then tries the whole cut again by itself, and reports it only past its setting `cut_room_bound` (`factorium help factorium-toml`), so 75 hides a failure until then. Everything else exits 1: a run with a job that ran and failed, one cancelled, one that has its runners when the limit is up and no run lost before it, one that waits for an approval, one whose jobs could not be read, the tool's own release run red, a tag that could not be taken away. What an earlier run lacked excuses none of these.
  - A tool whose `release.sh` is its own (dockhand's) exits 75 in this case and no other, its own tries over, its run cancelled and its tag taken away: never for an upload, a signature, a notarization or a formula that is wrong, nor for a run that ran and failed or that a person cancelled.
  - The tool's own release run, which the pushed tag starts, makes the archives the tap waits for. When that run ends other than green, the cut fails at once, printing its URL and each failed job's failed steps (from skeleton 43).
  - What it asks GitHub, and what it undoes when it ends or is sent TERM: "How the cut reads the tap's runs", below.
- `release.sh cut <vX.Y.Z>`: `prepare`, then `wait`, in one process, the limit counted from its start.
- `release.sh publish <vX.Y.Z> <dir>`: what the workflow's publish job runs. It writes `SHA256SUMS` of `<dir>`'s archives, uploads them to the release `vX.Y.Z` when it is there or makes it when it is not, then publishes it. A release left a draft (its tag taken away by a cut before this one deleted the release first) is published again: an upload leaves a draft a draft, and no other repository's token sees one, so `sunfmin/homebrew-tap`'s mirror would wait for it until the next cut ran out of time. Neither step makes a tag origin lacks (`--verify-tag`).
- `release.sh moon`: the toolchain `scripts/moon-path` names, installed where this host has none: it prints `moon version`, `moonc -v` and its `MOON_HOME`. `build`, `binary` and `dry` name the pair they built on.

## How the cut reads the tap's runs

Every call is `gh` on `sunfmin/homebrew-tap`, except the reads of the tool's own run (step 4), in this order:

1. `gh workflow run release.yml -f repo=<name> -f tag=<tag> -f archs=arm64` dispatches a run.
2. `gh run list --workflow release.yml --event workflow_dispatch --json databaseId,displayTitle` finds it: the newest run titled `<name> <tag>` other than the one newest before the dispatch, asked again every 5 seconds while there is none.
3. `gh run view <run> --json status,conclusion` every 15 seconds, until `completed`.
4. With each such read that is not green, when this cut pushed the tag, `gh run list -R sunfmin/<name> --event push --branch <tag> --json databaseId,displayTitle,status,conclusion,url` reads the tool's own run: the newest titled `release <tag>`, other than the one newest before the push, which an earlier cut on the same tag left. Completed with any conclusion but `success`, it ends the cut: `gh run view <run> -R sunfmin/<name> --json jobs` names the failed steps, and the tap's run is cancelled.
5. On a red run of the tap, `gh api repos/sunfmin/homebrew-tap/actions/runs/<run>/jobs` reads each job's `id`, `conclusion`, `runner_id` and how many `steps` it ran. A job not `skipped`, with `runner_id` 0 (or none) and no step, was never given a runner; a run that ended `failure` with such a job, every other one `success`, `skipped` or `cancelled`, lacked a runner. The jobs are taken only from a read that succeeded: a failing `gh api` prints the error's body on stdout, so the read is tried 5 times, 5 seconds apart, and gives no jobs when none succeeds, which is not a run that lacked a runner. The same read, of a run still `queued` or `in_progress` when the limit is up, tells whether a job waits for a runner and whether one failed (`conclusion` is null while a job goes on).
6. `gh api repos/sunfmin/homebrew-tap/check-runs/<job>/annotations` gives each job's annotations, and `gh run view <run> --log-failed` the failed steps' log, both printed on stderr.

A failing `gh run list` or `gh run view` is asked again within the limit. A cut that ends early runs `gh run cancel <run>` on a run not yet completed, also one GitHub made though `gh workflow run` failed, looked for once more. A cut that fails takes away a tag it pushed (`git push origin :refs/tags/<tag>`), after deleting the tool's GitHub release that tag's push made (`gh release delete <tag> -R sunfmin/<name> --yes`, when `gh release view` finds one): left, GitHub would turn it into a draft once its tag is gone, which `sunfmin/homebrew-tap`'s mirror waits on when the next cut pushes the tag again. A green one leaves it, as factorium tags that same commit after the cut, so the tag reaches origin once and runs the tool's release workflow once. A tag origin holds already on `HEAD` is left, and one on another commit fails the cut before any dispatch.

A `wait` (or `cut`) ended by TERM has 2 seconds before factorium kills it, its limit up or its daemon stopping: too short to cancel a run and then take its tag away. While the run it last dispatched goes on, or once it is green, it leaves both the run and the tag, and factorium waits for the version the tag names, installing it once the tap's formula has it. With no such run, none dispatched yet, one asked for that GitHub has not answered (2 seconds hold no look for it) or the last one red, nothing would publish the tag: it takes the tag away first, then the tool's release that tag's push made, and the version is cut again. Never the one left without the other.

## Trying a cut with nothing published

`cut` reads no file but the repository's and runs every program from `PATH`, which `scripts/moon-path` starts with the toolchain's `bin`. Given a pair already held (`TIDE_CLI_MOON_HOME`, `TIDE_CLI_MOON`, `TIDE_CLI_MOONC`, the home's `moon version` and `moonc -v` printing the two), it asks the channel nothing. So a cut runs with nothing published when, with `HOME` a scratch directory, `$HOME/.moon/bin` is that home and holds stand-ins for the build: `moon` (printing the pair's for `version`, its `build` writing a `main.exe` that says `<name> $RELEASE_VERSION`), `moonc` printing the pair's, `lipo` printing `arm64` and `ruby` that exits 0; outside it, on the `PATH` the cut starts with, as factorium's daemon's, `gh` answering the calls above, and `date` and `sleep` sharing a clock file so the wait takes no real time, since `wait` resolves no toolchain; and the repository (`packaging/release.sh`, `scripts/version.sh`, `scripts/moon-path`, `moon.mod`, one commit) has as `origin` a bare repository beside it. tide-cli's own `scripts/release_wbtest.mbt` is that harness, its `gh` stand-in playing a run green, red, never given a runner (whole, or its macOS job alone), cancelled or without jobs, and the tool's own run green or red, and sending TERM as it answers a given call; copy its stand-ins rather than write new ones.

## The version

A release's version is its tag's: `build` stamps it, and `moon.mod` is not edited. Any other build says `X.Y.Z+<commits>.g<commit>[.dirty]`, `X.Y.Z` from `moon.mod` ([every-tool](help:every-tool)).

## The toolchain

A tool builds on MoonBit's default channel's newest toolchain, whatever it is when the build starts: no file pins a version, and none is moved by hand. `scripts/moon-path`, which `tide-cli new` writes and `tide-cli upgrade` keeps, is the one place that names it. Sourced (`. scripts/moon-path`) at the start of the gate, `slow.sh`, `release.sh`, `[idle]` and a CI job, it:

1. reads `https://cli.moonbitlang.com/version.json`, which names the channel's `moon` and `moonc` (`--dev` and nightly builds are other channels, never read);
2. uses `$HOME/.moon` when its `moon version` and `moonc -v` print exactly that pair, else `<root>/<moonc version>`, `<root>` being `${XDG_DATA_HOME:-$HOME/.local/share}/tide-cli/moon` (`TIDE_CLI_MOON_ROOT` sets another);
3. with neither, downloads that version's archive and core by their exact version, checks the archive's sha256 against the channel's, bundles the core and checks the pair, all in a staging directory under `<root>/.stage`; Windows' zip is read by the first `tar` that reads zip (the one on `PATH`, else `$SYSTEMROOT/System32/tar.exe`, as Git Bash's own `tar` is GNU's), else by `unzip`, which GitHub's Windows runner lacks; and only then names it `<root>/<moonc version>` with a link (on Windows, a rename, tried again for 5 s while Windows refuses it). A download cut off, an install killed, or two at once never leave a half toolchain under that name, and never touch another;
4. puts its `bin` first on `PATH`, sets `MOON_HOME`, and exports the pair as `TIDE_CLI_MOON`, `TIDE_CLI_MOONC` and `TIDE_CLI_MOON_HOME`: sourced again under them (`release.sh` under the gate, a CI job's later steps), it keeps that pair and asks nothing, so one run builds on one toolchain however the channel moves meanwhile.

When the channel cannot be read, or the install fails, it says why and the run fails: it never builds on an older toolchain in its place. A toolchain installed stays, beside every other, `$HOME/.moon` among them, which it never changes: a repository still pinning its own reads that one as before. Asking the channel costs a second; a first build on a new version, the download and the core's bundling, about 30. A staging directory an install left when killed is not cleaned up: delete `<root>/.stage` when no build runs. `tide-cli --help` and `--version` read no channel. Outside a repository, `tide-cli moon` runs the copy of `scripts/moon-path` tide-cli carries and answers the pair and its home as one JSON object: a check of the toolchain needs neither a checkout nor a download of the script. A tool takes a fix of `scripts/moon-path` (such as reading Windows' zip without `unzip`, whose lack failed every `windows-x86_64` job of a tool made before it) by running `tide-cli upgrade` and committing what it rewrites.

A tool made by an older tide-cli, whose gate held `moon version` to its `.moon-version`, follows the channel in one change of its own, keeping every file it owns:

1. `tide-cli upgrade`: it rewrites `scripts/moon-path`, `gate.sh` and `packaging/release.sh` and each other file still the skeleton's; a file the tool owns or edited under its header it leaves, naming it under `left`, whose fix shows how to compare it with the skeleton's.
2. Delete `.moon-version`, a seed `upgrade` never writes: nothing reads it now, and `tide-cli doctor` names it. A `gate.sh` the tool owns still reads it: take the skeleton's toolchain lines into it, `. scripts/moon-path` and the line naming the pair, in place of its check (`doctor` names it until then).
3. Run the gate: `moon prove` and `--deny-warn` on the newest compiler are part of the move.
