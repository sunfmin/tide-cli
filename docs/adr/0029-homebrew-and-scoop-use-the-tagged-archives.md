# Homebrew and Scoop use the tagged archives

The GitHub release from ADR 0019 supplies both Linux archives and the Windows ZIP. Each build job extracts its archive and checks the version from the same path users install. Publication requires all three files for the same version.

The template in skeleton 39 keeps the signed Apple silicon build from ADR 0006 and adds two Linux URLs. The tap waits for the matching tag, verifies both Linux downloads against its `SHA256SUMS`, and inserts the digests into the formula. A missing or inconsistent download stops the update. Existing tools adopt this template with `tide-cli upgrade` if the skeleton still manages their release script.

The tide-cli manifest in [sunfmin/scoop-bucket](https://github.com/sunfmin/scoop-bucket) installs the Windows x64 ZIP, also tested under emulation on Windows 11 on ARM. The bucket maintainer can use Scoop's `checkver -u` to refresh its version, extraction directory, and hash from the release. Each tool needs its own manifest.
