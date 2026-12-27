///|
/// The path of the binary `binary` built, once per test run.
let built : Ref[String?] = Ref(None)

///|
/// `tide-cli` built for native, once per test run: the path of its binary.
async fn binary() -> String {
  if built.val is Some(path) {
    return path
  }
  let path = build()
  built.val = Some(path)
  path
}

///|
/// Builds `tide-cli` for native: the path of its binary.
async fn build() -> String {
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
/// stdout and stderr. Asked for JSON, with `--json` before them, unless in
/// `words`, `args` alone.
async fn tide_cli(
  args : Array[String],
  env~ : Map[String, String] = Map([]),
  words~ : Bool = false,
) -> (Int32, String, String) {
  let exe = binary()
  let args = if words { args } else { ["--json", ..args] }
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
      "- `tide-cli help output`: A command answers in words on stdout, made to be read as they are, or, with the global flag `--json`, in exactly one JSON object: that is the output contract.\n",
    ),
    msg=out,
  )
  assert_eq(tide_cli(["help"]).1, out)
  assert_eq(tide_cli(["-h"]).1, out)
}

///|
async test "tide-cli answers in words, a refusal as error and fix lines, and with --json one JSON object, the exit code the same" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root)
    let record = @fs.read_text("\{dir}/tide-cli.toml")
    assert_eq(tide_cli(["upgrade", "--dir", dir], words=true).0, 0)
    // A tool of skeleton 49: its answer tells the callers, in both.
    @fs.write_text(
      "\{dir}/tide-cli.toml",
      record.replace(old="skeleton = \{@skeleton.VERSION}", new="skeleton = 49"),
      create_mode=CreateOrTruncate,
    )
    let args = ["upgrade", "--dry-run", "--dir", dir]
    let (code, out, err) = tide_cli(args)
    assert_eq((code, err), (0, ""), msg=out)
    guard object(out).get("callers") is Some(String(callers)) else { fail(out) }
    let (code, said, err) = tide_cli(args, words=true)
    assert_eq((code, err), (0, ""), msg=said)
    assert_true(
      said.has_prefix("written:\n  - path: \{dir}/tide-cli.toml\n    why: "),
      msg=said,
    )
    assert_true(said.contains("\ncallers: \{callers}\n"), msg=said)
    // Refused: each fault's error and fix.
    let args = ["new", "Plans", "--dir", "\{dir}/gate.sh"]
    let (code, out, _) = tide_cli(args)
    guard object(out).get("faults")
      is Some(Array([Object(name), Object(target)])) else {
      fail(out)
    }
    let mut want = ""
    for fault in [name, target] {
      guard fault.get("message") is Some(String(message)) &&
        fault.get("fix") is Some(String(fix)) else {
        fail(out)
      }
      want += "error: \{message}\nfix: \{fix}\n"
    }
    assert_eq(tide_cli(args, words=true), (code, want, ""))
    assert_eq(code, 1)
  })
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
async test "tide-cli new sets a tool up, the fits' records made, its gate running slimfit check" {
  @scratch.with_dir("new", async fn(root) {
    let dir = "\{root}/plans"
    // --dry-run writes nothing, and answers the same `written`. Given no
    // description, it writes no stock one: it names the empty one.
    let (code, out, err) = tide_cli(["new", "plans", "--dir", dir, "--dry-run"])
    assert_eq((code, err), (0, ""), msg=out)
    guard object(out).get("written") is Some(Array(dry)) else { fail(out) }
    assert_true(out.contains("moon.mod's `description` is empty"), msg=out)
    assert_eq(@fs.readdir(root, include_hidden=true), [])
    let description = "Keeps an agent's \"plans\" between its sessions"
    let (code, out, err) = tide_cli([
      "new", "plans", "--dir", dir, "--description", description,
    ])
    assert_eq((code, err), (0, ""), msg=out)
    assert_true(!out.contains("`description` is empty"), msg=out)
    // Its description is the one given, quoted as moon.mod quotes; its
    // skill marks it an agent's at release.
    let moon_mod = @fs.read_text("\{dir}/moon.mod")
    assert_true(
      moon_mod.contains(
        "\ndescription = \"Keeps an agent's \\\"plans\\\" between its sessions\"\n",
      ),
      msg=moon_mod,
    )
    assert_true(@fs.exists("\{dir}/skills/plans/SKILL.md"), msg=out)
    let answer = object(out)
    guard answer.get("written") is Some(Array(written)) else { fail(out) }
    assert_eq(written, dry)
    assert_true(written.contains(Json::string("\{dir}/gate.sh")), msg=out)
    assert_true(!written.contains(Json::string("\{dir}/factorium.toml")))
    assert_true(!@fs.exists("\{dir}/factorium.toml"))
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
    // Where the fits do not run, it names each to install.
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
  })
}

///|
async test "upgrade from skeleton 54 and add leave an existing factorium.toml unread and unchanged" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root)
    let path = "\{dir}/factorium.toml"
    let legacy = "[idle]\ntasks = \"old task\"\n[cut]\nsteps = [\"packaging/release.sh prepare\"]\n"
    @fs.write_text(path, legacy, create_mode=CreateOrTruncate)
    assert_eq(@setup.read(dir).get("factorium.toml"), Some(""))
    @fs.write_text(
      "\{dir}/tide-cli.toml",
      "name = \"plans\"\nskeleton = 54\n",
      create_mode=CreateOrTruncate,
    )
    let shared = [
      "gate.sh", "packaging/release.sh", ".github/workflows/release.yml", "scripts/moon-path",
      "scripts/procs-left.sh",
    ]
    let current = Map([])
    for file in shared {
      current[file] = @fs.read_text("\{dir}/\{file}")
      let old = @skeleton.headed(file, "# factorium\n").replace(
        old="skeleton \{@skeleton.VERSION},",
        new="skeleton 54,",
      )
      @scratch.write_fixture(
        "\{dir}/\{file}",
        old,
        executable=@skeleton.executable(file),
      )
    }
    for index, args in [["upgrade"], ["upgrade"], ["add", "db"]] {
      let (code, out, err) = tide_cli([..args, "--dir", dir])
      assert_eq((code, err), (0, ""), msg=out)
      if index < 2 {
        guard object(out).get("left") is Some(Array([Object(left)])) else {
          fail(out)
        }
        assert_eq(left.get("path"), Some(Json::string(path)))
        assert_eq(left.get("integrate"), Some(Json::boolean(false)))
        assert_true(out.contains("obsolete"), msg=out)
        assert_true(out.contains("may be deleted"), msg=out)
      } else {
        assert_true(!out.contains("factorium"), msg=out)
      }
      if index == 1 {
        assert_eq(object(out).get("written"), Some(Json::array([])), msg=out)
      }
      assert_eq(@fs.read_text(path), legacy)
      for file in shared {
        let actual = @fs.read_text("\{dir}/\{file}")
        assert_eq(actual, current[file], msg=file)
        assert_true(!actual.to_lower().contains("factorium"), msg=file)
      }
      assert_true(
        @fs.read_text("\{dir}/tide-cli.toml").contains(
          "skeleton = \{@skeleton.VERSION}\n",
        ),
      )
    }
    assert_true(!rules(doctor(dir)).contains("release"))
  })
}

///|
async test "tide-cli new refuses each fault at once, writing nothing" {
  @scratch.with_dir("new", async fn(root) {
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
  })
}

///|
async test "tide-cli --version names the binary and its stamped version" {
  let (code, out, err) = tide_cli(["--version"], words=true)
  assert_eq((code, err), (0, ""))
  assert_true(out.has_prefix("tide-cli 0.1.0"), msg=out)
}

///|
async test "a release's binary says its tag's version" {
  // Written to a file, as moon's pre-build has it: /dev/stdout is POSIX's.
  @scratch.with_dir("new", async fn(root) {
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
  })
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

///|
using @scripts {git}
