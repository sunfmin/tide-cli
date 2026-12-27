Only when the owner asks for a release, run `sendoff plan NAME` with the repository name, for example `sendoff plan tide-cli`. Review the commits, versions, order and any refusals. A plan can report refusals even when it exits successfully. Once the plan is right, run `sendoff run <plan id>`. Resume an interrupted release with the same id.

sendoff pushes an annotated tag and watches both workflows. The tag starts `.github/workflows/release.yml` as `release vX.Y.Z` to build the Linux and Windows archives. sendoff dispatches the `sunfmin/homebrew-tap` workflow, which signs and notarizes the macOS arm64 build and checks the Linux archives against `SHA256SUMS` before publishing one formula for both systems. sendoff handles retries, verification and cleanup.

## How a user installs a released tool

What a tool's README tells its users, by platform. tide-cli writes no installer: each line below is the home of the script it runs, so a README gives the line and links there, never copying the script.

- On Linux (x86_64, arm64) or macOS 14 or later on arm64, run `brew install sunfmin/tap/<name>`. Linux requires a formula published with the multi-platform template from skeleton 39 or later, or one updated by hand.
- On Linux or Windows x64, download the archive for the platform from the tool's own GitHub release `vX.Y.Z` and check it against `SHA256SUMS`.
- For tide-cli on Windows, run `scoop bucket add sunfmin https://github.com/sunfmin/scoop-bucket` once, then `scoop install sunfmin/tide-cli`. Windows 11 on ARM runs the x64 build through emulation. Other tools need their own Scoop manifest.
- Without GitHub (from China): AtomGit's `sunfminag/homebrew-tap` (https://atomgit.com/sunfminag/homebrew-tap) serves two installers as assets of its `latest` release. Neither names a version: each reads the newest release that `sunfmin/homebrew-tap` mirrored to AtomGit.
  - Windows, in PowerShell, one tool:

    ```powershell
    & ([scriptblock]::Create((irm https://atomgit.com/sunfminag/homebrew-tap/releases/download/latest/install.ps1))) <name>
    ```

    or every tool it knows, `irm https://atomgit.com/sunfminag/homebrew-tap/releases/download/latest/install.ps1 | iex`. It takes `sunfminag/<name>`'s newest release with a Windows archive, checks it against `SHA256SUMS`, puts `<name>.exe` in `%USERPROFILE%\.local\bin` and adds that to the user's `PATH`.
  - macOS: `curl -fsSL https://atomgit.com/sunfminag/homebrew-tap/releases/download/latest/install.sh | sh -s -- <name>`, the signed binary into `~/.local/bin`.

  Each installer accepts only the tools listed in AtomGit's `sunfminag/homebrew-tap`. Add a new tool to that list there.

## What a tool needs

- A tracked `sendoff.toml` at the root. `tide-cli new` sets `archs = "arm64"` and lists the gate's tools in `needs` (docfit, slimfit and truefit). It omits the tool itself and any tool that depends on it. `tide-cli upgrade` creates this file only when missing. If the gate changes, update `needs` by hand. See `sendoff help repository`.
- An executable `packaging/release.sh` and `.github/workflows/release.yml`. `tide-cli upgrade` keeps both current while the skeleton owns them. The workflow checks out the tag by its full ref, then passes the name to the script. It publishes `<name>-X.Y.Z-linux-x86_64.tar.gz`, `…-linux-arm64.tar.gz`, `…-windows-x86_64.zip` and `SHA256SUMS`. A pull request changing either file builds all three archives without publishing.
- `description = "…"` in `moon.mod`: the formula's `desc`, as `tide-cli new --description` wrote it. The release checks it (below, "The formula's desc and its agent lines").
- `skills/<name>/SKILL.md`, which `tide-cli new` writes: a tool that has it is an agent's, and its formula says so (below).
- The same name for the repository, checkout directory, command and formula. The script reads the last part of `name` in `moon.mod` and uses `github.com/sunfmin/<name>`.

The [gate](help:gate) runs `sendoff check` locally before `packaging/release.sh dry`. This tests the tagged build without pushing a tag or publishing anything. `tide-cli doctor` reports a missing `sendoff check` under `gate_step` and a missing release script or dry run under `release`.

## The Mac build

Skeleton 60 targets macOS 14 (Sonoma). Run `tide-cli upgrade`. If the tool owns `packaging/release.sh`, make these changes by hand.

1. For both `build` and `dry`, `export MACOSX_DEPLOYMENT_TARGET=14.0` before compiling. Pass `--target-dir "_build/macos-$MACOSX_DEPLOYMENT_TARGET"` to `moon build`. Changing the environment alone lets moon reuse runtime objects built for macOS 26.
2. Beside the `lipo -archs` check, require `vtool -show-build "$bin"` to report `minos 14.0`. A stale object can still import `_posix_spawn_file_actions_addchdir`. Reject that exact symbol in `nm -u "$bin"`. The `_np` variant works on Sonoma.
3. In the formula's `on_macos` block, add `depends_on macos: :sonoma` beside `depends_on arch: :arm64`. Give the same minimum in the README and release notes.

On pull requests changing the script or workflow, `macos-15` builds with the macOS 26 SDK and runs `--version`. For tide-cli it also runs `new` and checks that Git initialized the requested directory.

## The formula's desc and its agent lines

Both `build` and `dry` check these rules first. A failure names the broken rule and exits 1.

- The desc, `moon.mod`'s `description`, is one English sentence of what the tool does for an agent. It is refused when it is empty, longer than 80 characters (Homebrew's `MAX_DESC_LENGTH`), starts with the tool's name (in any case), contains `binary` or `parses a command` (how the tool is made, not what it does), or ends with a period. `tide-cli`'s own: `Rules and generator for MoonBit CLIs whose help is the manual agents read first`.
- A tool whose repository holds `skills/<name>/SKILL.md` is an agent's. Its formula's first lines inside the class are `# audience: agent`, then `# agent-when: <text>`, the text being the skill's front-matter `description` on one line (folded lines joined, quotes taken off): the skill is its one home, the formula a copy each release writes. The description must begin with `Use when` and fit in 150 characters after folding and unquoting. Move details into the skill body. A tool with no skill gets neither line.

Skeleton 57 adds the 150-character limit. To bring an older tool up to date, follow these steps.

1. Run `tide-cli upgrade`. If the tool owns its release script or gate, compare it with a fresh `tide-cli new <name> --dir <scratch>` and bring over the changes.
2. Write `moon.mod`'s `description` to the rules above: in place of the skeleton's old `(the skeleton's stock description)`, or none, say what the tool does.
3. For a tool an agent uses, keep `skills/<name>/SKILL.md` with a short `Use when` description, as `tide-cli new` writes it.
4. Run `packaging/release.sh dry <scratch>`, a directory outside the repository: `<scratch>/<name>.rb` carries the agent lines exactly when the skill is there. The director runs the gate before pushing the default branch.

## The script's modes

- `release.sh build <vX.Y.Z[-pre]> <outdir>` writes the macOS arm64 binary `<name>` and formula `<name>.rb`. It checks the binary's version, architecture, minimum macOS and imports. The tap fills in the signed archive's URL and all three checksums.
- `release.sh dry [<outdir>]` checks the same files at the development version. Without a directory it uses a temporary one.
- `release.sh binary <vX.Y.Z[-pre]> <outdir>` writes just the binary for the current platform (`<name>.exe` on Windows) and checks its version.
- `release.sh publish <vX.Y.Z> <dir>` requires all three archives, writes `SHA256SUMS` and publishes them to the existing tag's GitHub release, including a draft. It uses `--verify-tag` when creating or editing the release.
- `release.sh moon` prints the toolchain's `moon version`, `moonc -v` and `MOON_HOME`.

## The version

A release's version is its tag's: `build` stamps it, and `moon.mod` is not edited. Any other build says `X.Y.Z+<commits>.g<commit>[.dirty]`, `X.Y.Z` from `moon.mod` ([every-tool](help:every-tool)).

## The toolchain

A tool builds on MoonBit's default channel's newest toolchain, whatever it is when the build starts: no file pins a version, and none is moved by hand. `scripts/moon-path`, which `tide-cli new` writes and `tide-cli upgrade` keeps, is the one place that names it. Sourced (`. scripts/moon-path`) at the start of the gate, `slow.sh`, `release.sh` and a CI job, it:

1. reads `https://cli.moonbitlang.com/version.json`, which names the channel's `moon` and `moonc` (`--dev` and nightly builds are other channels, never read);
2. uses `$HOME/.moon` when its `moon version` and `moonc -v` print exactly that pair, else `<root>/<moonc version>`, `<root>` being `${XDG_DATA_HOME:-$HOME/.local/share}/tide-cli/moon` (`TIDE_CLI_MOON_ROOT` sets another);
3. with neither, downloads that version's archive and core by their exact version, checks the archive's sha256 against the channel's, bundles the core and checks the pair, all in a staging directory under `<root>/.stage`; Windows' zip is read by the first `tar` that reads zip (the one on `PATH`, else `$SYSTEMROOT/System32/tar.exe`, as Git Bash's own `tar` is GNU's), else by `unzip`, which GitHub's Windows runner lacks; and only then names it `<root>/<moonc version>` with a link (on Windows, a rename, tried again for 5 s while Windows refuses it). A download cut off, an install killed, or two at once never leave a half toolchain under that name, and never touch another;
4. puts its `bin` first on `PATH`, sets `MOON_HOME`, and exports the pair as `TIDE_CLI_MOON`, `TIDE_CLI_MOONC` and `TIDE_CLI_MOON_HOME`: sourced again under them (`release.sh` under the gate, a CI job's later steps), it keeps that pair and asks nothing, so one run builds on one toolchain however the channel moves meanwhile.

When the channel cannot be read, or the install fails, it says why and the run fails: it never builds on an older toolchain in its place. A toolchain installed stays, beside every other, `$HOME/.moon` among them, which it never changes: a repository still pinning its own reads that one as before. Asking the channel costs a second; a first build on a new version, the download and the core's bundling, about 30. A staging directory an install left when killed is not cleaned up: delete `<root>/.stage` when no build runs. `tide-cli --help` and `--version` read no channel. Outside a repository, `tide-cli moon` runs the copy of `scripts/moon-path` tide-cli carries and answers the pair and its home as one JSON object: a check of the toolchain needs neither a checkout nor a download of the script. A tool takes a fix of `scripts/moon-path` (such as reading Windows' zip without `unzip`, whose lack failed every `windows-x86_64` job of a tool made before it) by running `tide-cli upgrade` and committing what it rewrites.

A tool made by an older tide-cli, whose gate held `moon version` to its `.moon-version`, follows the channel in one change of its own, keeping every file it owns:

1. `tide-cli upgrade`: it rewrites `scripts/moon-path`, `gate.sh` and `packaging/release.sh` and each other file still the skeleton's; a file the tool owns or edited under its header it leaves, naming it under `left`, whose fix shows how to compare it with the skeleton's.
2. Delete `.moon-version`, a seed `upgrade` never writes: nothing reads it now, and `tide-cli doctor` names it. A `gate.sh` the tool owns still reads it: take the skeleton's toolchain lines into it, `. scripts/moon-path` and the line naming the pair, in place of its check (`doctor` names it until then).
3. Run the gate: `moon prove` and `--deny-warn` on the newest compiler are part of the move.
