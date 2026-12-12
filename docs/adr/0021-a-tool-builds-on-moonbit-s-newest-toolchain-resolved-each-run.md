# A tool builds on MoonBit's newest toolchain, resolved each run

Until 2026-12-12 a tool pinned its toolchain: `.moon-version` for moon, `MOONC` in `packaging/release.sh` for moonc, moved by hand each MoonBit release, against one `$HOME/.moon` per host. The owner asked for "每次都用最新版的工具链": the newest toolchain, every time.

So `scripts/moon-path`, sourced before any step that runs moon, resolves it each run from MoonBit's default channel (version.json at cli.moonbitlang.com). It uses `$HOME/.moon` when that prints exactly the channel's pair, else a side-by-side install under `tide-cli/moon/<moonc version>` in the user's data directory, installing it when missing. The pair is exported and kept for the rest of the run. How, and how an older tool moves: `tide-cli help release`.

- **One resolver**: a tool's `scripts/moon-path` is tide-cli's own, copied as `packaging/release.sh` is (ADR 0007).
- **Exact versions, one distribution**: a toolchain is used only when it prints the channel's pair exactly, installed from that version's own archive (sha256 checked) and core, never `latest`'s, so a channel moving mid-install cannot mix releases.
- **Nothing half-made**: an install is built in a staging directory and named only once whole, by a link that fails when another named it first. `$HOME/.moon`, which other checkouts may pin, is never written.
- **No stale fallback**: when the channel cannot be read or the install fails, the run fails, saying why.
- **The default channel only**: `--dev` and nightly are opt-in channels.

The cost: a second per run, and about 30 s on the first build after a release (measured 2026-12-12). A gate can now go red on a MoonBit release with no commit of its own; that is the point.

## Considered Options

- **Keep the pin, moved per release**: the drift the owner asked to end.
- **Install `latest`, read its version after**: the channel moving between two downloads could mix releases.
- **Build on whatever `$HOME/.moon` holds**: not the newest, and not the same on two hosts.
