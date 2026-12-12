# A tool builds on MoonBit's newest toolchain, resolved each run

Until 2026-12-12 a tool pinned its toolchain: `.moon-version` held what `moon version` prints, `MOONC` in `packaging/release.sh` the compiler MoonBit's installer takes, and the gate ran the one moon at `$HOME/.moon/bin`. Every MoonBit release meant a change moving both by hand. A tool made meanwhile was flagged as mismatched against a host that had moved on, and a host could hold one `$HOME/.moon` for every checkout pinning one version. The owner asked that tide-cli "每次都用最新版的工具链": the newest toolchain, every time.

So `scripts/moon-path`, which tide-cli and every tool `new` writes source before any step that runs moon (the gate, `slow.sh`, `release.sh`, `[idle]`, a CI job), resolves the toolchain each run. It reads MoonBit's default channel (`https://cli.moonbitlang.com/version.json`, which names its `moon` and `moonc`). It uses `$HOME/.moon` when that prints exactly the pair, else a side-by-side install under `${XDG_DATA_HOME:-$HOME/.local/share}/tide-cli/moon/<moonc version>`, installing it when it is missing. The pair it chose is exported and kept by every later source in the same run. `tide-cli help release` says how it installs, and how a tool made before this moves to it.

- **One resolver.** A tool's `scripts/moon-path` is tide-cli's own, copied as `packaging/release.sh` is (ADR 0007), so one file names the toolchain for tide-cli and every tool.
- **Exact versions, from one distribution.** A toolchain is used only when its `moon version` and `moonc -v` print exactly the channel's pair. It is installed from that version's own archive and core, never `latest`'s, so a channel moving mid-install cannot mix two releases. The archive's sha256 is checked against the channel's.
- **Nothing half-made, nothing changed.** An install is built in a staging directory and named only once whole, with a link that fails when another install named it first. A failed or killed install, or two at once, leave no toolchain under the version's name, and touch none already there. `$HOME/.moon`, which other checkouts may still pin, is never written.
- **No stale fallback.** When the channel cannot be read, or the install fails, the run fails, saying why. A build on an older toolchain would pass a gate the next run's toolchain might fail.
- **The default channel only.** `--dev` and nightly toolchains are separate channels, read only when the owner opts in.

The cost is a request each run (about a second, measured 2026-12-12), and about 30 s on the first build after a release: download, bundling the core, the registry's index. A gate can now go red on a MoonBit release with no commit of its own. That is the point: the newest compiler's errors, `moon prove`'s among them, are found by the next gate.

## Considered Options

- **Keep the pin, moved by a cut of tide-cli for each release**: the drift the owner asked to end, and a host-wide `$HOME/.moon` every checkout must move at once.
- **Install `latest` and read the version after**: a channel moving between the two archives' downloads could pair one release's binaries with another's core.
- **Build on whatever `$HOME/.moon` holds**: not the newest, and not the same on two hosts.
