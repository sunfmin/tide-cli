///|
/// A stand-in of MoonBit's default channel in `root`/channel, read through
/// `file://`: `version.json` and, for each version `offer` adds, the archive
/// of each Unix target with its sha256, and its core; where tar writes zip
/// (bsdtar), Windows' zip and its core's too. A stand-in toolchain's
/// `moon` and `moonc` print their version; its `moon bundle` waits
/// `$SLOW_BUNDLE` seconds, so an install can be killed midway.
struct Channel {
  root : String
}

///|
/// What `moon version` and `moonc -v` print for the stand-in `version`.
fn pair(version : String) -> (String, String) {
  (
    "moon 0.1.\{version} (abc1234 2026-12-01)",
    "v1.0.0-\{version}+c0ffee (2026-12-01)",
  )
}

///|
/// The stand-in channel in a scratch directory, offering nothing yet; `None`
/// on Windows, whose installs unzip, which the stand-in does not build.
async fn channel() -> Channel? {
  if @env.get_env_var("OS") is Some("Windows_NT") {
    println("not run: the stand-in channel holds Unix archives")
    return None
  }
  let root = scratch()
  @fs.mkdir("\{root}/channel/cores", recursive=true)
  @fs.mkdir("\{root}/home", recursive=true)
  Some({ root, })
}

///|
/// Adds `version`'s archives and core to the channel; `broken` makes the
/// archive's sha256 one of a truncated download.
async fn Channel::add(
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
async fn Channel::offer(self : Channel, version : String) -> Unit {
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
async fn Channel::source(
  self : Channel,
  script : String,
  env~ : Map[String, String] = Map([]),
) -> (Int32, String) {
  let moon_path = @fs.realpath("scripts/moon-path")
  let all = {
    "HOME": "\{self.root}/home",
    "PATH": "/usr/bin:/bin",
    "TIDE_CLI_MOONBIT_URL": "file://\{self.root}/channel",
    "TIDE_CLI_MOON_ROOT": "\{self.root}/moon",
    "MOON_PATH": moon_path,
  }
  for key, value in env {
    all[key] = value
  }
  let ran = @process.run(
    "/bin/sh",
    ["-c", script],
    cwd=self.root,
    inherit_env=false,
    extra_env=all,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  (ran.exit_code, ran.stdout_text() + ran.stderr_text())
}

///|
/// What sourcing moon-path once leaves: the toolchain on PATH, by what it
/// prints, and MOON_HOME.
let use_it : String =
  #|. "$MOON_PATH" || exit 1
  #|moon version; moonc -v; echo "home $MOON_HOME"

///|
/// What `root`/moon holds, each name with what its link names: the
/// toolchains installed, by version.
async fn Channel::installed(self : Channel) -> Array[String] {
  let (_, said) = self.source(
    "cd moon 2>/dev/null || exit 0; for v in *; do [ -e \"$v\" ] && echo \"$v -> $(readlink \"$v\")\"; done",
  )
  said
  .split("\n")
  .filter(line => line != "")
  .map(line => line.to_owned())
  .collect()
}

///|
async test "moon-path follows the channel from one toolchain to the next, unedited, and reuses one it has" {
  guard channel() is Some(c) else { return }
  defer @async.protect_from_cancel(() => remove_scratch(c.root))
  c.add("a")
  c.offer("a")
  let (code, said) = c.source(use_it)
  assert_eq(code, 0, msg=said)
  assert_true(
    said.has_prefix(
      "\{pair("a").0}\n\{pair("a").1}\nhome \{c.root}/moon/1.0.0-a+c0ffee\n",
    ),
    msg=said,
  )
  // The channel moves on; the checkout is not touched.
  c.add("b")
  c.offer("b")
  let (code, said) = c.source(use_it)
  assert_eq(code, 0, msg=said)
  assert_true(
    said.has_prefix(
      "\{pair("b").0}\n\{pair("b").1}\nhome \{c.root}/moon/1.0.0-b+c0ffee\n",
    ),
    msg=said,
  )
  let both = c.installed()
  assert_eq(both.length(), 2, msg=both.join("\n"))
  // b again, its archives gone from the channel: what is here is used.
  @fs.remove("\{c.root}/channel/binaries/1.0.0-b+c0ffee", recursive=true)
  let (code, said) = c.source(use_it)
  assert_eq(code, 0, msg=said)
  assert_true(said.has_prefix("\{pair("b").0}\n"), msg=said)
  assert_true(!said.contains("installing"), msg=said)
  assert_eq(c.installed(), both)
  // a still prints a: a newer install changes no older one.
  let (_, said) = c.source("\{c.root}/moon/1.0.0-a+c0ffee/bin/moon version")
  assert_eq(said, "\{pair("a").0}\n")
  // Two installs, and $HOME, whose .moon other checkouts may pin, untouched.
  assert_eq(@fs.readdir("\{c.root}/home", include_hidden=true), [])
}

///|
async test "moon-path uses $HOME/.moon where it prints the channel's pair, installing nothing" {
  guard channel() is Some(c) else { return }
  defer @async.protect_from_cancel(() => remove_scratch(c.root))
  c.add("a")
  c.offer("a")
  // A toolchain printing a, at $HOME/.moon, made by hand.
  let (code, said) = c.source(
    "mkdir -p \"$HOME/.moon/bin\" && cp \"\{c.root}/build/a/bin/moon\" \"\{c.root}/build/a/bin/moonc\" \"$HOME/.moon/bin/\" && chmod +x \"$HOME/.moon/bin/\"*",
  )
  assert_eq(code, 0, msg=said)
  let (code, said) = c.source(use_it)
  assert_eq(code, 0, msg=said)
  assert_true(said.contains("home \{c.root}/home/.moon\n"), msg=said)
  assert_eq(c.installed(), [])
}

///|
async test "moon-path fails, changing nothing, when the channel cannot be read or an archive is not what it says" {
  guard channel() is Some(c) else { return }
  defer @async.protect_from_cancel(() => remove_scratch(c.root))
  c.add("a")
  c.offer("a")
  let (code, said) = c.source(use_it)
  assert_eq(code, 0, msg=said)
  let before = c.installed()
  // No version.json: no older toolchain stands in for the one it would name.
  @fs.remove("\{c.root}/channel/version.json")
  let (code, said) = c.source(use_it)
  assert_eq(code, 1, msg=said)
  assert_true(said.contains("cannot read MoonBit's latest"), msg=said)
  assert_true(!said.contains("home "), msg=said)
  assert_eq(c.installed(), before)
  // An archive whose sha256 is not the channel's: a cut-off download.
  c.add("b", broken=true)
  c.offer("b")
  let (code, said) = c.source(use_it)
  assert_eq(code, 1, msg=said)
  assert_true(said.contains("has sha256"), msg=said)
  assert_eq(c.installed(), before)
  let (_, staged) = c.source("ls moon/.stage")
  assert_true(!staged.contains("1.0.0-b"), msg=staged)
}

///|
async test "an install killed midway names nothing, and the next run installs whole" {
  guard channel() is Some(c) else { return }
  defer @async.protect_from_cancel(() => remove_scratch(c.root))
  c.add("a")
  c.offer("a")
  let (code, said) = c.source(
    "(. \"$MOON_PATH\") & pid=$!; sleep 1; kill -9 $pid; wait $pid; ls moon",
    env={ "SLOW_BUNDLE": "3" },
  )
  ignore(code)
  assert_true(said.contains("Killed"), msg=said)
  assert_eq(c.installed(), [])
  let (code, said) = c.source(use_it)
  assert_eq(code, 0, msg=said)
  assert_true(said.has_prefix("\{pair("a").0}\n\{pair("a").1}\n"), msg=said)
}

///|
async test "two runs installing at once both use one whole toolchain" {
  guard channel() is Some(c) else { return }
  defer @async.protect_from_cancel(() => remove_scratch(c.root))
  c.add("a")
  c.offer("a")
  let (code, said) = c.source(
    "for i in 1 2 3; do (. \"$MOON_PATH\" && echo \"ran $(moonc -v) $MOON_HOME\") >\"out.$i\" 2>&1 & done; wait; cat out.1 out.2 out.3",
    env={ "SLOW_BUNDLE": "1" },
  )
  assert_eq(code, 0, msg=said)
  let ran = said
    .split("\n")
    .filter(line => line.has_prefix("ran "))
    .map(line => line.to_owned())
    .collect()
  let want = "ran \{pair("a").1} \{c.root}/moon/1.0.0-a+c0ffee"
  assert_eq(ran, [want, want, want], msg=said)
  assert_eq(c.installed().length(), 1, msg=said)
  let (_, staged) = c.source("ls moon/.stage")
  assert_eq(
    staged.split("\n").filter(l => l != "").collect().length(),
    1,
    msg=staged,
  )
}

///|
async test "moon-path installs Windows' zip with Windows' own tar, never calling unzip" {
  guard channel() is Some(c) else { return }
  defer @async.protect_from_cancel(() => remove_scratch(c.root))
  c.add("a")
  c.offer("a")
  guard @fs.exists("\{c.root}/channel/cores/core-1.0.0-a+c0ffee.zip") else {
    println("not run: this host's tar writes no zip")
    return
  }
  // Git Bash on GitHub's Windows runner, as moon-path sees it: `uname` says
  // MINGW, the tar on PATH is GNU's, reading no zip, there is no unzip, and
  // $SYSTEMROOT/System32/tar.exe is bsdtar.
  let stubs =
    #|mkdir -p win-bin win/System32
    #|stub() { printf '#!/bin/sh\n%s\n' "$2" >"$1"; chmod +x "$1"; }
    #|stub win-bin/uname 'echo MINGW64_NT-10.0-26100'
    #|stub win-bin/cygpath 'echo "$2"'
    #|stub win-bin/tar 'case "$2" in *.zip) echo "tar: This does not look like a tar archive" >&2; exit 2 ;; esac; exec /usr/bin/tar "$@"'
    #|stub win-bin/unzip 'echo called >>"$HOME/../unzip-called"; echo "unzip: command not found" >&2; exit 127'
    #|stub win/System32/tar.exe 'exec /usr/bin/tar "$@"'
  let (code, said) = c.source(stubs)
  assert_eq(code, 0, msg=said)
  let (code, said) = c.source(use_it, env={
    "PATH": "\{c.root}/win-bin:/usr/bin:/bin",
    "SYSTEMROOT": "\{c.root}/win",
  })
  assert_eq(code, 0, msg=said)
  assert_true(
    said.has_prefix(
      "\{pair("a").0}\n\{pair("a").1}\nhome \{c.root}/moon/1.0.0-a+c0ffee\n",
    ),
    msg=said,
  )
  assert_true(@fs.exists("\{c.root}/moon/1.0.0-a+c0ffee/lib/core/moon.mod"))
  assert_true(!@fs.exists("\{c.root}/unzip-called"), msg=said)
}

///|
/// What `tide-cli moon` answers against the channel, toolchains kept in
/// `root`/moon, with no pair held from the run that started the test: its
/// exit code and stdout, stderr after it.
async fn Channel::tide_cli_moon(self : Channel) -> (Int32, String) {
  let (code, out, err) = tide_cli(["moon"], env={
    "HOME": "\{self.root}/home",
    "TIDE_CLI_MOONBIT_URL": "file://\{self.root}/channel",
    "TIDE_CLI_MOON_ROOT": "\{self.root}/moon",
    "TIDE_CLI_MOON_HOME": "",
    "TIDE_CLI_MOON": "",
    "TIDE_CLI_MOONC": "",
  })
  (code, out + err)
}

///|
async test "tide-cli moon resolves the toolchain as scripts/moon-path does, outside any repository, and answers it" {
  guard channel() is Some(c) else { return }
  defer @async.protect_from_cancel(() => remove_scratch(c.root))
  c.add("a")
  c.offer("a")
  let (code, said) = c.tide_cli_moon()
  assert_eq(code, 0, msg=said)
  let home = "\{c.root}/moon/1.0.0-a+c0ffee"
  let want : Json = {
    "moon": Json::string(pair("a").0),
    "moonc": Json::string(pair("a").1),
    "home": Json::string(home),
  }
  assert_eq(@json.parse(said.split("\n").next().unwrap().to_owned()), want)
  // Installed where scripts/moon-path installs it, and reused.
  let installed = c.installed()
  assert_eq(installed.length(), 1, msg=installed.join("\n"))
  let (code, said) = c.tide_cli_moon()
  assert_eq(code, 0, msg=said)
  assert_true(!said.contains("installing"), msg=said)
  // No channel: refused with scripts/moon-path's reason, nothing changed.
  @fs.remove("\{c.root}/channel/version.json")
  let (code, said) = c.tide_cli_moon()
  assert_eq(code, 1, msg=said)
  assert_true(
    said.has_prefix("{\"error\":") &&
    said.contains("moon-path: cannot read MoonBit's latest"),
    msg=said,
  )
  assert_eq(c.installed(), installed)
}
