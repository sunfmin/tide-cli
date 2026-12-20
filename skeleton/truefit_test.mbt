///|
/// `body` run on a scratch directory holding the files of a new tool `demo`,
/// as `new` writes them, staged in a git repository of its own.
async fn with_tool_tree(body : async (String) -> Unit) -> Unit {
  @scratch.with_dir("truefit", async fn(dir) {
    for file in @skeleton.files("demo") {
      write(dir, file.0, file.1, executable=file.2)
    }
    sh(dir, "git init --quiet && git add --all") |> ignore
    body(dir)
  })
}

///|
/// Writes `text` at `path` under `dir`, making its directories.
async fn write(
  dir : String,
  path : String,
  text : String,
  executable~ : Bool = false,
) -> Unit {
  let full = "\{dir}/\{path}"
  match full.rev_find("/") {
    Some(i) =>
      @fs.mkdir(full[:i].to_owned(), recursive=true, allow_existing=true)
    None => ()
  }
  @fs.write_text(
    full,
    text,
    create_mode=CreateOrTruncate,
    permission=if executable { 0o755 } else { 0o644 },
  )
}

///|
/// Runs `script` with `sh -c` in `dir`: its exit code, stdout and stderr.
async fn sh(dir : String, script : String) -> (Int32, String, String) {
  let ran = @process.run(
    "sh",
    ["-c", script],
    cwd=dir,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  (ran.exit_code, ran.stdout_text(), ran.stderr_text())
}

///|
/// `truefit check` in `dir`: its exit code and the kinds of what fails.
async fn check(dir : String) -> (Int32, Array[String]) {
  let (code, out, err) = sh(dir, "truefit check")
  let json = @json.parse(out) catch { _ => fail("\{out}\n\{err}") }
  let kinds = match json {
    { "failing": Array(failing), .. } =>
      failing.map(f => {
        guard f is { "kind": String(kind), .. } else { "" }
        kind
      })
    _ => []
  }
  (code, kinds)
}

///|
/// The skeleton's gate.sh from its version check of truefit to its
/// `truefit check`.
fn truefit_block() -> String raise {
  let gate = @skeleton.files("demo")
    .iter()
    .find_first(f => f.0 == "gate.sh")
    .map(f => f.1)
    .unwrap_or("")
  guard gate.find("truefit_said=") is Some(start) &&
    gate.find("\ntruefit check\n") is Some(end) else {
    fail("no truefit block:\n\{gate}")
  }
  gate[start:end + "\ntruefit check\n".length()].to_owned()
}

///|
/// The block run with a stand-in truefit printing `said` for `--version`
/// (none at all with `said` empty): its exit code and stderr, and whether
/// it ran `truefit check`.
async fn gate_with_truefit(said : String) -> (Int32, String, Bool) {
  @scratch.with_dir("truefit-version", async fn(dir) {
    if said != "" {
      write(
        dir,
        "bin/truefit",
        "#!/bin/sh\ncase \"$1\" in --version) echo '\{said}' ;; check) touch ran ;; esac\n",
        executable=true,
      )
    }
    let script = "set -eu\nPATH=\"$PWD/bin:/usr/bin:/bin\"\n\{truefit_block()}"
    let (code, _, err) = sh(dir, script)
    (code, err, @fs.exists("\{dir}/ran"))
  })
}

///|
async test "the gate refuses a truefit older than the first with check, naming the upgrade, and runs none in its place" {
  for said in ["truefit 0.1.43", "truefit 0.0.99 (abc)", ""] {
    let (code, err, ran) = gate_with_truefit(said)
    assert_eq((said, code, ran), (said, 1, false), msg=err)
    assert_true(
      err.contains("needs truefit \{@skeleton.TRUEFIT} or newer, and this is: "),
      msg=err,
    )
    assert_true(err.contains("brew upgrade sunfmin/tap/truefit"), msg=err)
  }
  for
    said in ["truefit \{@skeleton.TRUEFIT}", "truefit 0.1.100", "truefit 1.0.0"] {
    let (code, err, ran) = gate_with_truefit(said)
    assert_eq((said, code, ran), (said, 0, true), msg=err)
  }
}

///|
async test "test-names.sh lists each test of the sources git knows, a skipped one aside, and fails when it cannot read one" {
  with_tool_tree(async fn(dir) {
    write(
      dir,
      "extra/extra_test.mbt",
      (
        #|///|
        #|test "plain" {
        #|}
        #|
        #|///|
        #|async test "waits {\"at\": 1}" {
        #|}
        #|
        #|///|
        #|/// Not yet.
        #|#skip("flaky")
        #|test "skipped" {
        #|}
        #|
        #|///|
        #|test "after a skipped one" {
        #|  let s = "test \"inside\" {"
        #|}
      ),
    )
    write(dir, "_build/old_test.mbt", "test \"built\" {\n}\n")
    let (code, out, err) = sh(dir, "scripts/test-names.sh")
    assert_eq(code, 0, msg=err)
    let names = out.split("\n").map(n => n.to_owned()).collect()
    for
      name in [
        "plain", "waits {\"at\": 1}", "after a skipped one", "the manual is whole",
      ] {
      assert_true(names.contains(name), msg=out)
    }
    for name in ["skipped", "built", "inside"] {
      assert_true(!names.contains(name), msg=out)
    }
    // An unreadable source is a failure, never a shorter list.
    // A missing tracked file also fails under Windows and as root.
    let (stage, _, err) = sh(
      dir, "git add extra/extra_test.mbt && rm extra/extra_test.mbt",
    )
    assert_eq(stage, 0, msg=err)
    let (code, _, _) = sh(dir, "scripts/test-names.sh")
    assert_true(code != 0)
    // Outside a git repository nothing says which sources are the tool's.
    sh(dir, "rm -rf .git") |> ignore
    let (code, _, _) = sh(dir, "scripts/test-names.sh")
    assert_true(code != 0)
  })
}

///|
async test "a new tool passes truefit check; an undeclared stand-in and an unchecked promise each fail it until declared" {
  with_tool_tree(async fn(dir) {
    // The tap currently ships truefit for macOS only.
    let (skip, _, _) = sh(
      dir, "test \"$(uname -s)\" != Darwin && ! command -v truefit",
    )
    if skip == 0 {
      return
    }
    assert_eq(check(dir), (0, []))
    // A stand-in in tests/standins/, where truefit looks unasked.
    write(
      dir,
      "tests/standins/fake-echo",
      "#!/bin/sh\necho \"$@\"\n",
      executable=true,
    )
    assert_eq(check(dir), (1, ["no-contract"]))
    let (_, sha, _) = sh(
      dir, "shasum -a 256 tests/standins/fake-echo | cut -d' ' -f1",
    )
    let truefit = @fs.read_text("\{dir}/truefit.toml")
    let standin =
      $|
      $|[[standin]]
      $|name = "echo"
      $|run = ["tests/standins/fake-echo"]
      $|real = ["echo"]
      $|no_faults = { why = "echo prints its words", sha256 = "\{sha.trim()}" }
      $|
      $|[[standin.case]]
      $|name = "hello"
      $|args = ["hello"]
      $|
    write(dir, "truefit.toml", truefit + standin)
    assert_eq(check(dir), (0, []))
    // A promise a decision makes, no test named for it.
    write(
      dir, "docs/adr/0001-a-refusal-exits-with-its-code.md", "# A refusal exits with its code\n\nA refusal never exits 0.\n",
    )
    assert_eq(check(dir), (1, ["unmarked-candidate"]))
    sh(
      dir, "truefit promise --mark $(truefit promise | sed -n 's/.*\"hash\": *\"\\([0-9a-f]*\\)\".*/\\1/p' | head -1) promise",
    )
    |> ignore
    assert_eq(check(dir), (1, ["unregistered-promise"]))
    let promise =
      #|
      #|[[promise]]
      #|name = "a-refusal-never-exits-0"
      #|says = "A refusal never exits 0."
      #|source = "docs/adr/0001-a-refusal-exits-with-its-code.md:3"
      #|check = ["test a refusal exits with its code, an answer 0"]
      #|
    write(dir, "truefit.toml", truefit + standin + promise)
    assert_eq(check(dir), (0, []))
    // The test it names, renamed: the promise is no longer checked.
    write(
      dir,
      "truefit.toml",
      truefit +
      standin +
      promise.replace(old="an answer 0\"]", new="an answer zero\"]"),
    )
    assert_eq(check(dir), (1, ["unchecked-promise"]))
  })
}
