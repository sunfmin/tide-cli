# Linux and Windows are released as the tool's own GitHub release

Superseded by ADR 0033 for tagging and recovery. The archive workflow remains in place.

Since 2026-12-11 the platforms from ADR 0018 ship together. Linux x86_64 and arm64 and Windows x86_64 are released, in tide-cli and in every tool `tide-cli new` makes. macOS arm64 stays the tap's signed build (ADR 0006).

`.github/workflows/release.yml` runs on a tag `vX.Y.Z`. Each runner calls `packaging/release.sh binary vX.Y.Z OUT` on the toolchain from ADR 0021. The binary must report `<name> X.Y.Z`. The workflow publishes `<name>-X.Y.Z-<os>-<arch>.tar.gz` (Windows `.zip`) and `SHA256SUMS` as the repository's GitHub release `vX.Y.Z`. The tap mirrors that release to atomgit.com once `SHA256SUMS` is there.

The former cut kept a successful tag so the workflow ran once per version. On failure it deleted the GitHub release before removing the tag, to avoid leaving a draft invisible to the tap. ADR 0033 explains why a published version now keeps its tag.

A pull request that changes the workflow or `packaging/release.sh` builds each platform and publishes nothing. The workflow is the skeleton's, copied as it is: it reads the tool's name from `moon.mod`, as `packaging/release.sh` does. `tide-cli upgrade` brings it to a tool made before it.

## Considered Options

- **The archives on the tap's release, beside the signed macOS one**: the tap would publish what it does not sign, and its `atomgit` job reads the tool's own release.
- Removing a successful tag and pushing it again would start the workflow twice.
