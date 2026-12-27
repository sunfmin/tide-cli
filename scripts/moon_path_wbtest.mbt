///|
/// What sourcing moon-path once leaves: the toolchain on PATH, by what it
/// prints, and MOON_HOME.
let use_it : String =
  #|. "$MOON_PATH" || exit 1
  #|moon version; moonc -v; echo "home $MOON_HOME"

///|
async test "moon-path follows the channel from one toolchain to the next, unedited, and reuses one it has" {
  guard Channel::new() is Some(c) else { return }
  defer @async.protect_from_cancel(() => c.remove())
  c.add("a")
  c.offer("a")
  let (code, said) = c.source(use_it)
  assert_eq(code, 0, msg=said)
  assert_true(
    said.has_prefix(
      "\{pair("a").0}\n\{pair("a").1}\nhome \{c.bench.root}/moon/1.0.0-a+c0ffee\n",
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
      "\{pair("b").0}\n\{pair("b").1}\nhome \{c.bench.root}/moon/1.0.0-b+c0ffee\n",
    ),
    msg=said,
  )
  let both = c.installed()
  assert_eq(both.length(), 2, msg=both.join("\n"))
  // b again, its archives gone from the channel: what is here is used.
  @fs.remove("\{c.bench.root}/channel/binaries/1.0.0-b+c0ffee", recursive=true)
  let (code, said) = c.source(use_it)
  assert_eq(code, 0, msg=said)
  assert_true(said.has_prefix("\{pair("b").0}\n"), msg=said)
  assert_true(!said.contains("installing"), msg=said)
  assert_eq(c.installed(), both)
  // a still prints a: a newer install changes no older one.
  let (_, said) = c.source(
    "\{c.bench.root}/moon/1.0.0-a+c0ffee/bin/moon version",
  )
  assert_eq(said, "\{pair("a").0}\n")
  // Two installs, and $HOME, whose .moon other checkouts may pin, untouched.
  assert_eq(@fs.readdir("\{c.bench.root}/home", include_hidden=true), [])
}

///|
async test "moon-path uses $HOME/.moon where it prints the channel's pair, installing nothing" {
  guard Channel::new() is Some(c) else { return }
  defer @async.protect_from_cancel(() => c.remove())
  c.add("a")
  c.offer("a")
  // A toolchain printing a, at $HOME/.moon, made by hand.
  let (code, said) = c.source(
    "mkdir -p \"$HOME/.moon/bin\" && cp \"\{c.bench.root}/build/a/bin/moon\" \"\{c.bench.root}/build/a/bin/moonc\" \"$HOME/.moon/bin/\" && chmod +x \"$HOME/.moon/bin/\"*",
  )
  assert_eq(code, 0, msg=said)
  let (code, said) = c.source(use_it)
  assert_eq(code, 0, msg=said)
  assert_true(said.contains("home \{c.bench.root}/home/.moon\n"), msg=said)
  assert_eq(c.installed(), [])
}

///|
async test "moon-path fails, changing nothing, when the channel cannot be read or an archive is not what it says" {
  guard Channel::new() is Some(c) else { return }
  defer @async.protect_from_cancel(() => c.remove())
  c.add("a")
  c.offer("a")
  let (code, said) = c.source(use_it)
  assert_eq(code, 0, msg=said)
  let before = c.installed()
  // No version.json: no older toolchain stands in for the one it would name.
  @fs.remove("\{c.bench.root}/channel/version.json")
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
  // curl's own --retry: macOS 27.3's curl 8.14.1 then exits 0 on a 404 or a
  // missing file://, and the failures above pass for reads.
  assert_true(!@fs.read_text("scripts/moon-path").contains("--retry"))
}

///|
async test "an install killed midway names nothing, and the next run installs whole" {
  guard Channel::new() is Some(c) else { return }
  defer @async.protect_from_cancel(() => c.remove())
  c.add("a")
  c.offer("a")
  let (code, said) = c.source(
    "(. \"$MOON_PATH\") & pid=$!; sleep 1; kill -9 $pid && wait $pid",
    env={ "SLOW_BUNDLE": "3" },
  )
  // Some shells omit the diagnostic for a killed background job.
  assert_eq(code, 128 + 9, msg=said)
  assert_eq(c.installed(), [])
  let (code, said) = c.source(use_it)
  assert_eq(code, 0, msg=said)
  assert_true(said.has_prefix("\{pair("a").0}\n\{pair("a").1}\n"), msg=said)
}

///|
async test "two runs installing at once both use one whole toolchain" {
  guard Channel::new() is Some(c) else { return }
  defer @async.protect_from_cancel(() => c.remove())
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
  let want = "ran \{pair("a").1} \{c.bench.root}/moon/1.0.0-a+c0ffee"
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
/// The channel offering a, on a bench that is Git Bash on GitHub's Windows
/// runner as moon-path sees it: `uname` says MINGW, the tar on PATH is GNU's,
/// reading no zip, there is no unzip, and $SYSTEMROOT/System32/tar.exe is
/// bsdtar. `sleep` only logs. `mv` logs, refuses its first `$REFUSED` calls as
/// Windows does a directory with an open file, and at its call `$NAMED_AT`
/// another install has just named the target. `None` where tar writes no zip.
async fn windows() -> Channel? {
  guard Channel::new() is Some(c) else { return None }
  c.add("a")
  c.offer("a")
  guard @fs.exists("\{c.bench.root}/channel/cores/core-1.0.0-a+c0ffee.zip") else {
    println("not run: this host's tar writes no zip")
    c.remove()
    return None
  }
  let mv =
    #|echo mv >>"$LOG"
    #|tried=$(grep -c '^mv$' "$LOG")
    #|[ "$tried" != "${NAMED_AT:-}" ] || cp -R "$1" "$2"
    #|[ "$tried" -gt "${REFUSED:-0}" ] && exec /bin/mv "$@"
    #|echo "mv: cannot move '$1' to '$2': Permission denied" >&2
    #|exit 1
  for
    program in [
      ("uname", "echo MINGW64_NT-10.0-26100"),
      ("cygpath", "echo \"$2\""),
      (
        "tar", "case \"$2\" in *.zip) echo \"tar: This does not look like a tar archive\" >&2; exit 2 ;; esac; exec /usr/bin/tar \"$@\"",
      ),
      (
        "unzip", "echo unzip >>\"$LOG\"; echo \"unzip: command not found\" >&2; exit 127",
      ),
      ("sleep", "echo \"sleep $1\" >>\"$LOG\""),
      ("mv", mv),
    ] {
    c.bench.program(program.0, "#!/bin/sh\n\{program.1}\n")
  }
  @fs.mkdir("\{c.bench.root}/win/System32", recursive=true)
  @scratch.write_fixture(
    "\{c.bench.root}/win/System32/tar.exe",
    "#!/bin/sh\nexec /usr/bin/tar \"$@\"\n",
    executable=true,
  )
  Some(c)
}

///|
/// Sources moon-path on `windows`' bench: its exit code, what it printed, and
/// how often it called `mv` and waited a second.
async fn install_on_windows(
  c : Channel,
  env : Map[String, String],
) -> (Int32, String, Int32, Int32) {
  env["SYSTEMROOT"] = "\{c.bench.root}/win"
  let (code, said) = c.source(use_it, env~)
  let log = c.bench.log()
  assert_true(!log.contains("unzip"), msg=said)
  (
    code,
    said,
    log.filter(line => line == "mv").length(),
    log.filter(line => line == "sleep 1").length(),
  )
}

///|
/// What `use_it` prints first with a installed and used.
fn using_a(c : Channel) -> String {
  "\{pair("a").0}\n\{pair("a").1}\nhome \{c.bench.root}/moon/1.0.0-a+c0ffee\n"
}

///|
async test "moon-path installs Windows' zip with Windows' own tar, never calling unzip, trying a refused rename again" {
  guard windows() is Some(c) else { return }
  defer @async.protect_from_cancel(() => c.remove())
  let (code, said, tried, waited) = install_on_windows(c, { "REFUSED": "2" })
  assert_eq(code, 0, msg=said)
  assert_true(said.has_prefix(using_a(c)), msg=said)
  assert_eq((tried, waited), (3, 2), msg=said)
  assert_true(
    @fs.exists("\{c.bench.root}/moon/1.0.0-a+c0ffee/lib/core/moon.mod"),
  )
}

///|
async test "moon-path gives up a rename Windows always refuses, naming it and leaving nothing" {
  guard windows() is Some(c) else { return }
  defer @async.protect_from_cancel(() => c.remove())
  let (code, said, tried, waited) = install_on_windows(c, { "REFUSED": "99" })
  assert_eq(code, 1, msg=said)
  assert_eq((tried, waited), (6, 5), msg=said)
  assert_true(said.contains("moon-path: cannot rename "), msg=said)
  assert_true(said.contains("Permission denied"), msg=said)
  assert_eq(c.installed(), [])
  assert_eq(@fs.readdir("\{c.bench.root}/moon/.stage"), [])
}

///|
async test "moon-path uses the toolchain another install names between two tries of the rename" {
  guard windows() is Some(c) else { return }
  defer @async.protect_from_cancel(() => c.remove())
  let (code, said, tried, _) = install_on_windows(c, {
    "REFUSED": "99",
    "NAMED_AT": "2",
  })
  assert_eq(code, 0, msg=said)
  assert_true(said.has_prefix(using_a(c)), msg=said)
  assert_true(!said.contains("cannot rename"), msg=said)
  assert_eq(tried, 2, msg=said)
  assert_eq(@fs.readdir("\{c.bench.root}/moon/.stage"), [])
}
