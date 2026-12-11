# Linux and Windows are released as the tool's own GitHub release

Felix decided on 2026-12-11 to release the platforms ADR 0018 shows passing, as sunfmin/wxread does. Linux x86_64 and arm64 and Windows x86_64 are released, in tide-cli and in every tool `tide-cli new` makes. macOS arm64 stays the tap's signed build (ADR 0006); Intel macOS has no moon.

`.github/workflows/release.yml` runs on a tag `vX.Y.Z`. On each platform's GitHub runner it runs `packaging/release.sh binary vX.Y.Z`, which installs the pinned moon, builds the binary and fails unless it says `<name> X.Y.Z`. It publishes `<name>-X.Y.Z-<os>-<arch>.tar.gz` (Windows `.zip`) and `SHA256SUMS` as the repository's GitHub release `vX.Y.Z`. sunfmin/homebrew-tap's `atomgit` job mirrors that release to atomgit.com once `SHA256SUMS` is there.

The tag is the one `release.sh cut` pushes. A green cut leaves it there, as factorium tags that same commit after the cut, so the workflow runs once per version. A failed cut takes the tag away, and `--verify-tag` then publishes nothing. A release made before the cut failed is deleted with its tag, the release first, as GitHub turns a release whose tag is gone into a draft, which only the repository's own token sees: the tap, which mirrors the release, would wait on it. A draft left all the same is published again by the next run on the tag (`release.sh publish`).

A pull request that changes the workflow or `packaging/release.sh` builds each platform and publishes nothing. The workflow is the skeleton's, copied as it is: it reads the tool's name from `moon.mod`, as `packaging/release.sh` does. `tide-cli upgrade` brings it to a tool made before it.

## Considered Options

- **The archives on the tap's release, beside the signed macOS one**: the tap would publish what it does not sign, and its `atomgit` job reads the tool's own release.
- **The cut taking its tag away when green too, as before**: the workflow would run on the cut's push and again on factorium's, the first racing the tag's removal.
