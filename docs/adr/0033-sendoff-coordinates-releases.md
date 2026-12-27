# sendoff coordinates releases for tide-cli and the tools it generates

Supersedes ADR 0006 for the release check and ADR 0019 for tagging and recovery. The platforms and archive formats in ADR 0018 and ADR 0029 stay the same.

Only when the owner asks for a release, run `sendoff plan tide-cli` here or `sendoff plan NAME` for a generated tool. Review the commits, versions, order and any refusals, then run `sendoff run <plan id>`. Resume an interrupted release with the same id.

Two workflows share a tag. A failed tap run can coincide with a successful archive upload. Deleting the tag at that point breaks an existing download. sendoff records the plan, pushes an annotated tag, dispatches the tap workflow and checks both workflows before removing an unpublished tag. It handles retries, verifies the signed Mac archive and formula and checks the installed command.

The gate runs `sendoff check` before `packaging/release.sh dry`. The first calls `packaging/release.sh build vX.Y.Z OUT` to check the arm64 binary and formula. The second restores the development version for the rest of the gate.

The tag starts the repository's `.github/workflows/release.yml` with the title `release vX.Y.Z` that sendoff looks for. The workflow checks out the full tag ref and passes the tag name to `binary` and `publish`. It builds the Linux and Windows archives and publishes them with their checksums. The tap signs and notarizes the macOS build.

The repository owns `sendoff.toml`. Skeleton 59 supplies it when missing so a tool can keep its own gate dependencies and release settings.
