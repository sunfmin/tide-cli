A tool is released through Homebrew, for macOS arm64, by `packaging/release.sh`, the same script in every tool: factorium's `[cut]` runs it, never a person.

## What a tool needs

- `packaging/release.sh`, which `tide-cli new` writes and `tide-cli upgrade` keeps. It is copied as it is: the tool's name is the last part of `name` in `moon.mod`. A tool with a release script of its own takes this one by deleting its own and running `tide-cli upgrade`.
- `[cut]` in `factorium.toml`, a seed, so a tool older than its release adds it by hand, as below.
- `description = "…"` in `moon.mod`: the formula's `desc`, the tool's name when there is none.
- Its repository at `github.com/sunfmin/<name>`: the cut pushes the tag there, and the tap's workflow builds from it.

```toml
{const:CUT}
```

`tide-cli doctor` answers the script, the `[cut]` or the gate's `dry` missing, under its rule `release`.

## The script's modes

- `release.sh dry [<outdir>]`: what the gate runs ([gate](help:gate)): the cut's build at the development version, its formula checked, nothing published.
- `release.sh build <vX.Y.Z[-pre]> <outdir>`: the binary `<name>`, checked to be arm64 and to say that version, and the formula `<name>.rb`, its url and sha256 left for the tap to fill in. It signs nothing and needs no secret.
- `release.sh cut <vX.Y.Z>`: `build`, then the tag pushed to origin, then the release workflow of `sunfmin/homebrew-tap` run on it and waited for: that workflow signs, notarizes and publishes. A run GitHub never started (it ended in failure, no runner given to any job and no step run) is dispatched again on the same tag. Any other red run fails the cut at once: one whose step ran, one cancelled, one with no job. Every red run's annotations are printed, the only reason there is for a job that never ran.
  - The wait is bounded: `RELEASE_WAIT_LIMIT` seconds from the cut's start, 2400 unless set, every run dispatched again within it. `[cut]`'s `limit` is longer, so the cut gives up by itself before factorium ends it.
  - A cut that ends early cancels the run it last dispatched, if that has not completed, then takes away the tag it pushed.
- `release.sh moon`: installs the moon `.moon-version` pins where `$HOME/.moon/bin` has none, for a CI runner.

## The version

A release's version is its tag's: `build` stamps it, and `moon.mod` is not edited. Any other build says `X.Y.Z+<commits>.g<commit>[.dirty]`, `X.Y.Z` from `moon.mod` ([every-tool](help:every-tool)).

Moving `.moon-version` moves `MOONC` in the script too, the same toolchain by its compiler's version: `dry` fails while the two differ. The script is the skeleton's, so a tool moves both by `tide-cli upgrade`, then `.moon-version` as a new tool's seed has it (`tide-cli upgrade --help`).
