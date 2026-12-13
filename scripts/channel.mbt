///|
/// A stand-in of MoonBit's default channel in `root`/channel, read through
/// `file://`: `version.json` and, for each version `offer` adds, the archive
/// of each Unix target with its sha256, and its core; where tar writes zip
/// (bsdtar), Windows' zip and its core's too. A stand-in toolchain's
/// `moon` and `moonc` print their version; its `moon bundle` waits
/// `$SLOW_BUNDLE` seconds, so an install can be killed midway. It is read
/// on a bench, whose `root` is the channel's.
pub struct Channel {
  bench : Bench
  root : String
}

///|
/// What `moon version` and `moonc -v` print for the stand-in `version`.
pub fn pair(version : String) -> (String, String) {
  (
    "moon 0.1.\{version} (abc1234 2026-12-01)",
    "v1.0.0-\{version}+c0ffee (2026-12-01)",
  )
}

///|
/// The stand-in channel on a new bench, offering nothing yet; `None` on
/// Windows, whose installs unzip, which the stand-in does not build.
pub async fn Channel::new() -> Channel? {
  guard Bench::new() is Some(bench) else { return None }
  @fs.mkdir("\{bench.root}/channel/cores", recursive=true)
  Some({ bench, root: bench.root, })
}

///|
/// Removes the channel and its bench.
pub async fn Channel::remove(self : Channel) -> Unit {
  self.bench.remove()
}

///|
/// Adds `version`'s archives and core to the channel; `broken` makes the
/// archive's sha256 one of a truncated download.
pub async fn Channel::add(
  self : Channel,
  version : String,
  broken~ : Bool = false,
) -> Unit {
  let (moon, moonc) = pair(version)
  let name = "1.0.0-\{version}+c0ffee"
  let build = "\{self.root}/build/\{version}"
  @fs.mkdir("\{build}/bin/internal", recursive=true)
  @fs.mkdir("\{build}/include", recursive=true)
  @fs.mkdir("\{build}/core/core", recursive=true)
  @fs.write_text(
    "\{build}/bin/moon",
    "#!/bin/sh\ncase \"$1\" in\nversion) echo '\{moon}' ;;\nbundle) sleep \"${SLOW_BUNDLE:-0}\" ;;\nesac\n",
  )
  @fs.write_text("\{build}/bin/moonc", "#!/bin/sh\necho '\{moonc}'\n")
  @fs.write_text("\{build}/bin/internal/tcc", "")
  @fs.write_text("\{build}/core/core/moon.mod", "name = \"moonbitlang/core\"\n")
  let binaries = "\{self.root}/channel/binaries/\{name}"
  @fs.mkdir(binaries, recursive=true)
  let script =
    #|set -e
    #|tar czf "$2/archive.tar.gz" -C "$1" bin include
    #|tar czf "$3/core-$4.tar.gz" -C "$1/core" core
    #|for target in darwin-aarch64 linux-x86_64 linux-aarch64; do
    #|    cp "$2/archive.tar.gz" "$2/moonbit-$target.tar.gz"
    #|    sum=$(shasum -a 256 "$2/archive.tar.gz" 2>/dev/null || sha256sum "$2/archive.tar.gz")
    #|    [ -z "$5" ] || sum=$(head -c 100 "$2/archive.tar.gz" | shasum -a 256 2>/dev/null || head -c 100 "$2/archive.tar.gz" | sha256sum)
    #|    echo "${sum%% *}  moonbit-$target.tar.gz" >"$2/moonbit-$target.tar.gz.sha256"
    #|done
    #|rm "$2/archive.tar.gz"
    #|# Windows' zips, where tar writes them (bsdtar).
    #|tar --version | grep -q bsdtar || exit 0
    #|# Programs Windows runs as they are, .exe: here, executable.
    #|chmod +x "$1"/bin/* "$1/bin/internal/tcc"
    #|tar -a -cf "$2/archive.zip" -C "$1" bin include
    #|tar -a -cf "$3/core-$4.zip" -C "$1/core" core
    #|mv "$2/archive.zip" "$2/moonbit-windows-x86_64.zip"
    #|sum=$(shasum -a 256 "$2/moonbit-windows-x86_64.zip" 2>/dev/null || sha256sum "$2/moonbit-windows-x86_64.zip")
    #|echo "${sum%% *}  moonbit-windows-x86_64.zip" >"$2/moonbit-windows-x86_64.zip.sha256"
  let ran = @process.run(
    "/bin/sh",
    [
      "-c",
      script,
      "sh",
      build,
      binaries,
      "\{self.root}/channel/cores",
      name,
      if broken {
        "broken"
      } else {
        ""
      },
    ],
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  assert_eq(ran.exit_code, 0, msg=ran.stderr_text())
}

///|
/// The channel's `version.json` names `version`'s pair, as the real one does.
pub async fn Channel::offer(self : Channel, version : String) -> Unit {
  let (moon, moonc) = pair(version)
  let moon = moon.strip_prefix("moon ").unwrap().to_owned()
  @fs.write_text(
    "\{self.root}/channel/version.json",
    "{\"items\":[{\"name\":\"moon\",\"version\":\"\{moon}\",\"path\":\"bin/moon\"},{\"name\":\"moonc\",\"version\":\"\{moonc}\",\"path\":\"bin/moonc\"}]}",
  )
}

///|
/// Runs `script` in `sh` after sourcing tide-cli's `scripts/moon-path`
/// against the channel, toolchains kept in `root`/moon; its exit code and
/// what it printed, stderr after stdout.
pub async fn Channel::source(
  self : Channel,
  script : String,
  env~ : Map[String, String] = Map([]),
) -> (Int32, String) {
  let all = {
    "TIDE_CLI_MOONBIT_URL": "file://\{self.root}/channel",
    "TIDE_CLI_MOON_ROOT": "\{self.root}/moon",
    "MOON_PATH": @fs.realpath("scripts/moon-path"),
  }
  for key, value in env {
    all[key] = value
  }
  let ran = self.bench.run(script, cwd=self.root, env=all)
  (ran.code, ran.out + ran.err)
}

///|
/// What sourcing moon-path once leaves: the toolchain on PATH, by what it
/// prints, and MOON_HOME.
pub let use_it : String =
  #|. "$MOON_PATH" || exit 1
  #|moon version; moonc -v; echo "home $MOON_HOME"

///|
/// What `root`/moon holds, each name with what its link names: the
/// toolchains installed, by version.
pub async fn Channel::installed(self : Channel) -> Array[String] {
  let (_, said) = self.source(
    "cd moon 2>/dev/null || exit 0; for v in *; do [ -e \"$v\" ] && echo \"$v -> $(readlink \"$v\")\"; done",
  )
  said
  .split("\n")
  .filter(line => line != "")
  .map(line => line.to_owned())
  .collect()
}
