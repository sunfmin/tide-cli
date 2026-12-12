///|
/// `tide-cli` built for native: the path of its binary.
async fn binary() -> String {
  let built = @process.run(
    "moon",
    ["build", "--target", "native", "cmd/main"],
    stdout=Collect,
    stderr=Collect,
  ) catch {
    error => fail(unstarted("moon", error))
  }
  let path = built
    .stdout_text()
    .split("\n")
    .filter_map(line => {
      let line = line.trim()
      if line.has_suffix("main.exe") {
        line.split(" ").to_array().last().map(path => path.to_owned())
      } else {
        None
      }
    })
  guard path.next() is Some(path) else {
    fail("`moon build` named no main.exe: \{built.stdout_text()}")
  }
  path
}

///|
/// Why `program` did not start, with the PATH it was looked for on.
fn unstarted(program : String, error : Error) -> String {
  let path = @env.get_env_var("PATH").unwrap_or("")
  "`\{program}` could not be run: \{error}; PATH is \{path}"
}

///|
/// The fits a tool's gate runs, which `tide-cli new` sets up.
let fits : Array[String] = ["slimfit", "docfit", "truefit"]

///|
/// Whether every one of `fits` runs on this host. They ship for macOS only
/// (sunfmin/homebrew-tap), so the Linux runners of
/// `.github/workflows/platforms.yml` have none (ADR 0018), and the tests
/// that set them up or run a tool's gate check up to that and no further.
/// tide-cli's own gate runs all three, so wherever it runs nothing is left
/// out.
async fn fits_here() -> Bool {
  for fit in fits {
    let _ = @process.run(fit, ["--help"], stdout=Collect, stderr=Collect, accepted_exit_code=_ => {
      true
    }) catch {
      _ => return false
    }
  }
  true
}

///|
/// What the real binary answers `args`, with `env` added: its exit code,
/// stdout and stderr.
async fn tide_cli(
  args : Array[String],
  env~ : Map[String, String] = Map([]),
) -> (Int32, String, String) {
  let exe = binary()
  let ran = @process.run(
    exe,
    args,
    extra_env=env,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  ) catch {
    error => fail(unstarted(exe, error))
  }
  (ran.exit_code, ran.stdout_text(), ran.stderr_text())
}

///|
async test "the binary names itself tide-cli" {
  let (code, out, err) = tide_cli(["--help"])
  assert_eq((code, err), (0, ""))
  assert_true(out.has_prefix("# `tide-cli`\n"), msg=out)
}

///|
async test "tide-cli --help answers the index, as help with no topic does" {
  let (code, out, err) = tide_cli(["--help"])
  assert_eq((code, err), (0, ""))
  assert_eq(out, @rules.manual().index())
  assert_true(
    out.contains(
      "- `tide-cli help output`: Every command prints exactly one JSON object on stdout, or a stream command one per line, the last its answer: that is the output contract.\n",
    ),
    msg=out,
  )
  assert_eq(tide_cli(["help"]).1, out)
  assert_eq(tide_cli(["-h"]).1, out)
}

///|
async test "tide-cli help all prints the whole manual" {
  let (code, out, err) = tide_cli(["help", "all"])
  assert_eq((code, err), (0, ""))
  assert_eq(out, @rules.manual().manual())
  let topics = out
    .split("\n")
    .filter(line => line.has_prefix("### `tide-cli help "))
    .map(line => line.to_owned())
    .to_array()
  assert_eq(topics.length(), @rules.topics().length())
  assert_eq(topics[0], "### `tide-cli help beliefs`")
}

///|
async test "tide-cli help <topic> answers that topic" {
  let (code, out, err) = tide_cli(["help", "words"])
  assert_eq((code, err), (0, ""))
  assert_true(out.has_prefix("# `tide-cli help words`\n\nTerms go in"), msg=out)
  assert_eq(out, @rules.manual().topic_help("words"))
}

///|
async test "tide-cli help refuses a topic that does not exist" {
  let (code, out, _) = tide_cli(["help", "crates"])
  assert_eq(code, 1)
  assert_true(
    out.has_prefix("{\"error\":\"no topic `crates`; topics are "),
    msg=out,
  )
}

///|
/// A directory of its own for one test, which the test removes with
/// `remove_scratch`.
async fn scratch() -> String {
  @fs.tmpdir(prefix="tide-cli-new-")
}

///|
/// Removes `root`, a `scratch` directory, and the git repositories it may
/// hold. git writes its objects read-only, and Windows deletes a read-only
/// file only once it is made writable, which `@fs.remove` does not do and
/// Git Bash's `rm -rf` does. Every test removes its root through this, so
/// none can miss it when what it runs starts making a repository.
async fn remove_scratch(root : String) -> Unit {
  let ran = @process.run("rm", ["-rf", root], stderr=Collect, accepted_exit_code=_ => {
    true
  })
  guard ran.exit_code == 0 else {
    fail("`rm -rf \{root}` exited \{ran.exit_code}: \{ran.stderr_text()}")
  }
}

///|
/// The one JSON object `out` holds.
fn object(out : String) -> Map[String, Json] raise {
  match @json.parse(out) {
    Object(object) => object
    _ => fail("not one JSON object: \{out}")
  }
}

///|
/// The codes of the faults a refusal names.
fn codes(answer : Map[String, Json]) -> Array[String] {
  guard answer.get("faults") is Some(Array(faults)) else { return [] }
  faults.filter_map(fault => {
    if fault is Object(fault) && fault.get("code") is Some(String(code)) {
      Some(code)
    } else {
      None
    }
  })
}

///|
async test "tide-cli new sets a tool up whose gate is green as written" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = "\{root}/plans"
  let (code, out, err) = tide_cli(["new", "plans", "--dir", dir])
  assert_eq((code, err), (0, ""), msg=out)
  let answer = object(out)
  guard answer.get("written") is Some(Array(written)) else { fail(out) }
  assert_true(written.contains(Json::string("\{dir}/gate.sh")), msg=out)
  for path in written {
    guard path is String(path) else { fail(out) }
    assert_true(@fs.exists(path), msg=path)
  }
  // Nothing it ran failed, and its gate runs `slimfit check`.
  guard answer.get("findings") is Some(Array(findings)) else { fail(out) }
  let said = findings.map(finding => finding.stringify()).join("\n")
  let gate_sh = @fs.read_text("\{dir}/gate.sh")
  assert_true(gate_sh.contains("\nslimfit check\n"), msg=gate_sh)
  assert_true(!gate_sh.contains("\nmoon test"), msg=gate_sh)
  assert_true(!said.contains("exited"), msg=said)
  assert_true(@fs.exists("\{dir}/.git"), msg=said)
  // Where the fits do not run, it names each to install, and the gate,
  // which runs them, is not run.
  if !fits_here() {
    for fit in fits {
      assert_true(said.contains("`\{fit}` could not be run"), msg=said)
    }
    return
  }
  // slimfit and docfit are set up.
  assert_true(!said.contains("slimfit"), msg=said)
  assert_true(@fs.exists("\{dir}/.slimfit/baseline.json"), msg=said)
  assert_true(@fs.exists("\{dir}/docfit.toml"), msg=said)
  tool_gate(dir)
}

///|
async test "tide-cli new finds on the gate's host the toolchain its pins and the release script's compiler name" {
  // The gate holds `moon version` to .moon-version and `release.sh dry` holds
  // `moonc -v` to MOONC: where both pass, `new` finds the same toolchain, so
  // a pin moved in one place and not the others goes red here. A Windows
  // runner runs no gate, and its moon is `moon.exe`.
  if @env.get_env_var("OS") is Some("Windows_NT") {
    println("not run: no gate runs on Windows")
    return
  }
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let (code, out, err) = tide_cli([
    "new",
    "plans",
    "--dir",
    "\{root}/plans",
    "--dry-run",
  ])
  assert_eq((code, err), (0, ""), msg=out)
  guard object(out).get("findings") is Some(Array(findings)) else { fail(out) }
  let said = findings.map(finding => finding.stringify()).join("\n")
  assert_true(!said.contains(".moon/bin"), msg=said)
}

///|
/// The `[idle] tasks` line of the tool at `dir`, as its `factorium.toml`
/// holds it.
async fn idle_tasks(dir : String) -> String {
  let factorium = @fs.read_text("\{dir}/factorium.toml")
  for line in factorium.split("\n") {
    if line.strip_prefix("tasks = \"") is Some(rest) {
      return rest.trim_end(chars="\"").to_owned()
    }
  }
  fail("no tasks line: \{factorium}")
}

///|
async test "a new tool's idle line finds moon under the daemon's PATH, which has none" {
  // factorium's daemon is launchd's on a Mac: no Windows host runs it.
  if @env.get_env_var("OS") is Some("Windows_NT") {
    println("not run: factorium runs no idle line on Windows")
    return
  }
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  // Each program the line runs, a stand-in that needs moon, as slimfit's
  // moonbit suite does to build and test.
  let stubs = "\{root}/bin"
  @fs.mkdir(stubs)
  for program in ["tide-cli", "slimfit", "truefit", "docfit"] {
    @fs.write_text(
      "\{stubs}/\{program}",
      "#!/bin/sh\nexec moon version >/dev/null\n",
      permission=0o755,
    )
  }
  let home = @env.get_env_var("HOME").unwrap_or("")
  let ran = @process.run(
    "/bin/sh",
    ["-c", idle_tasks(dir)],
    cwd=dir,
    inherit_env=false,
    extra_env={ "HOME": home, "PATH": "\{stubs}:/usr/bin:/bin" },
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  assert_eq(ran.exit_code, 0, msg=ran.stderr_text())
}

///|
async test "tide-cli new --dry-run writes nothing" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = "\{root}/plans"
  let (code, out, err) = tide_cli(["new", "plans", "--dir", dir, "--dry-run"])
  assert_eq((code, err), (0, ""), msg=out)
  guard object(out).get("written") is Some(Array(written)) else { fail(out) }
  assert_true(written.contains(Json::string("\{dir}/moon.mod")), msg=out)
  assert_true(!@fs.exists(dir))
  assert_eq(@fs.readdir(root, include_hidden=true), [])
}

///|
async test "tide-cli new refuses each fault at once, writing nothing" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  // bad_name
  let (code, out, _) = tide_cli(["new", "Plans", "--dir", "\{root}/a"])
  assert_eq(code, 1)
  let answer = object(out)
  assert_eq(codes(answer), ["bad_name"])
  assert_true(
    answer
    .get("faults")
    .unwrap()
    .stringify()
    .contains("\"fix\":\"give a name of lowercase ASCII letters"),
    msg=out,
  )
  assert_true(!@fs.exists("\{root}/a"))
  // not_empty, and bad_name with it
  @fs.mkdir("\{root}/full")
  @fs.write_text("\{root}/full/.keep", "")
  let (code, out, _) = tide_cli(["new", "my--tool", "--dir", "\{root}/full"])
  assert_eq(code, 1)
  assert_eq(codes(object(out)), ["bad_name", "not_empty"])
  assert_eq(@fs.readdir("\{root}/full", include_hidden=true), [".keep"])
  // not_a_directory
  @fs.write_text("\{root}/file", "x")
  let (code, out, _) = tide_cli(["new", "plans", "--dir", "\{root}/file"])
  assert_eq(code, 1)
  let answer = object(out)
  assert_eq(codes(answer), ["not_a_directory"])
  // Compared as JSON, not as text: the answer escapes Windows' `\`.
  let fault : Json = {
    "code": "not_a_directory",
    "message": "`\{root}/file` is a file",
    "fix": "give `--dir` a directory that is missing or empty",
  }
  assert_eq(answer.get("faults"), Some([fault]))
  assert_eq(@fs.read_text("\{root}/file"), "x")
}

///|
async test "tide-cli --version names the binary and its stamped version" {
  let (code, out, err) = tide_cli(["--version"])
  assert_eq((code, err), (0, ""))
  assert_true(out.has_prefix("tide-cli 0.1.0"), msg=out)
}

///|
async test "a release's binary says its tag's version" {
  // Written to a file, as moon's pre-build has it: /dev/stdout is POSIX's.
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let ran = @process.run(
    "sh",
    ["scripts/version.sh", "moon.mod", "\{root}/version.mbt"],
    extra_env={ "RELEASE_VERSION": "2.3.4" },
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  assert_eq(ran.exit_code, 0, msg=ran.stderr_text())
  assert_eq(
    @fs.read_text("\{root}/version.mbt"),
    "///|\n/// The version, stamped when the binary was built.\nlet version : String = \"2.3.4\"\n",
  )
}

///|
async test "the binary moon builds on this Mac is arm64 only" {
  // `lipo` is the Mac's: on another host there is no Mac binary to ask.
  let ran = @process.run("lipo", ["-archs", binary()], stdout=Collect) catch {
    _ => {
      println("not run: this host has no lipo, so it is no Mac")
      return
    }
  }
  assert_eq(ran.stdout_text(), "arm64\n")
}
