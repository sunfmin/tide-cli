///|
/// A directory of its own for one test, removed by `remove`.
async fn scratch() -> String {
  @fs.tmpdir(prefix="tide-cli-setup-")
}

///|
/// Removes `root`, a `scratch` directory, and the git repositories it holds,
/// whose objects git writes read-only.
async fn remove(root : String) -> Unit {
  let _ = @process.run("rm", ["-rf", root], accepted_exit_code=_ => true)
}

///|
/// Runs git in `dir`, kept from the user's config and any enclosing repo:
/// what it printed.
async fn git(dir : String, args : Array[String]) -> String {
  let ran = @process.run(
    "git",
    ["-c", "user.name=t", "-c", "user.email=t@example.com"] + args,
    cwd=dir,
    extra_env={
      "GIT_CEILING_DIRECTORIES": dir,
      "GIT_CONFIG_GLOBAL": "/dev/null",
      "GIT_CONFIG_NOSYSTEM": "1",
    },
    stdout=Collect,
    stderr=Collect,
  )
  ran.stdout_text().trim().to_owned()
}

///|
/// Writes `files`, each a path with what it holds, under `dir`.
async fn write_all(dir : String, files : Array[(String, String, Bool)]) -> Unit {
  for file in files {
    let path = "\{dir}/\{file.0}"
    if path.rev_find("/") is Some(i) {
      @fs.mkdir(path[:i], recursive=true, allow_existing=true)
    }
    @fs.write_text(path, file.1, create_mode=CreateOrTruncate)
  }
}

///|
/// The tool `name` as `tide-cli new` writes its files (no program run
/// there but `git init`, as slimfit reads only a repository), under `root`.
async fn fresh(root : String, name~ : String = "plans") -> String {
  let dir = "\{root}/\{name}"
  write_all(dir, @skeleton.files(name))
  git(dir, ["init", "--quiet"]) |> ignore
  dir
}

///|
/// Every file under `dir` but git's, by its path, with what it holds.
async fn snapshot(dir : String) -> Map[String, String] {
  let files : Map[String, String] = Map([])
  async fn walk(rel : String) -> Unit {
    let at = if rel == "" { dir } else { "\{dir}/\{rel}" }
    for name in @fs.readdir(at, include_hidden=true, sort=true) {
      let path = if rel == "" { name } else { "\{rel}/\{name}" }
      match @fs.kind("\{dir}/\{path}") {
        Directory => if name != ".git" { walk(path) }
        _ => files[path] = @fs.read_text("\{dir}/\{path}")
      }
    }
  }
  walk("")
  files
}

///|
/// Whether slimfit runs on this host: it ships for macOS alone (ADR 0018),
/// so where it does not, what it would judge is `unchecked`.
async fn slimfit_here() -> Bool {
  let _ = @process.run("slimfit", ["--help"], stdout=Collect, stderr=Collect, accepted_exit_code=_ => {
    true
  }) catch {
    _ => return false
  }
  true
}

///|
async test "every file the skeleton writes, with every capability, read reads back" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove(root))
  let files = @skeleton.files("plans", chosen=@skeleton.adds())
  write_all(root, files)
  let read = @setup.read(root)
  let unread = files.filter(f => !read.contains(f.0)).map(f => f.0)
  assert_eq(unread, [])
}

///|
async test "a scan of a tool fresh from new finds no drift but slimfit's baseline, which new's slimfit init measures" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove(root))
  let dir = fresh(root)
  let scan = @setup.scan(dir, agent_cli="\{root}/none")
  let found = scan.findings.map(f => (f.rule, f.files))
  if slimfit_here() {
    assert_eq(found, [(Slimfit, [@drift.slimfit_baseline])])
    assert_eq(scan.unchecked, [])
  } else {
    assert_eq(found, [])
    assert_eq(scan.unchecked.map(u => u.has_prefix("slimfit: ")), [true])
  }
}

///|
async test "a scan reads agent-cli's newest commit for tide-cli's own repository, or names it unchecked; a tool's never" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove(root))
  // agent-cli's stand-in: a repository with one commit.
  let agent_cli = "\{root}/agent-cli"
  @fs.mkdir(agent_cli)
  git(agent_cli, ["init", "--quiet"]) |> ignore
  git(agent_cli, ["commit", "--quiet", "--allow-empty", "-m", "newest"])
  |> ignore
  let newest = git(agent_cli, ["rev-parse", "HEAD"])
  // tide-cli's own repository, its pin older.
  let dir = "\{root}/tide-cli"
  @fs.mkdir(dir)
  git(dir, ["init", "--quiet"]) |> ignore
  @fs.write_text("\{dir}/moon.mod", "name = \"sunfmin/tide-cli\"\n")
  @fs.write_text("\{dir}/.agent-cli-rev", "0".repeat(40) + "\n")
  let ours = (scan : @drift.Scan) => {
    scan.findings.filter(f => f.rule is (AgentCli | AgentCliRev))
  }
  let found = ours(@setup.scan(dir, agent_cli~))
  assert_eq(found.map(f => (f.rule, f.finding)), [
    (
      AgentCli,
      "agent-cli's newest commit is \{newest}; `.agent-cli-rev` pins \{"0".repeat(40)}",
    ),
  ])
  assert_true(
    found[0].fix.contains("write \{newest} to `.agent-cli-rev`"),
    msg=found[0].fix,
  )
  // At the newest commit, no finding.
  @fs.write_text("\{dir}/.agent-cli-rev", newest, create_mode=CreateOrTruncate)
  assert_eq(ours(@setup.scan(dir, agent_cli~)), [])
  // agent-cli unread: unchecked, and no finding.
  let unread = @setup.scan(dir, agent_cli="\{root}/none")
  assert_eq(ours(unread), [])
  assert_eq(
    unread.unchecked.filter(u => u.has_prefix("agent_cli: ")).length(),
    1,
    msg=unread.unchecked.join("\n"),
  )
  // A tool's own: agent-cli is never read, so never unchecked.
  let tool = fresh(root)
  let scan = @setup.scan(tool, agent_cli="\{root}/none")
  assert_true(
    !scan.unchecked.iter().any(u => u.has_prefix("agent_cli: ")),
    msg=scan.unchecked.join("\n"),
  )
}

///|
async test "upgrade names slimfit's setup, which it never writes, as missing, and writes it not" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove(root))
  let dir = fresh(root)
  for dry_run in [true, false] {
    let answer = @setup.upgrade(dir, dry_run~)
    guard answer is Upgraded(plan, ..) else {
      fail(ToJson::to_json(answer).stringify())
    }
    assert_eq(plan.written, [])
    guard ToJson::to_json(answer) is Object(json) else { fail("no object") }
    if slimfit_here() {
      guard json.get("missing") is Some(Array([Object(missing)])) else {
        fail(Json::object(json).stringify())
      }
      assert_eq(missing.get("rule"), Some(Json::string("slimfit")))
      assert_eq(
        missing.get("files"),
        Some(Json::array([Json::string(@drift.slimfit_baseline)])),
      )
      assert_eq(json.get("unchecked"), Some(Json::array([])))
    } else {
      assert_eq(json.get("missing"), Some(Json::array([])))
      guard json.get("unchecked") is Some(Array([String(why)])) else {
        fail(Json::object(json).stringify())
      }
      assert_true(why.has_prefix("slimfit: "), msg=why)
    }
    assert_true(!@fs.exists("\{dir}/\{@drift.slimfit_baseline}"))
  }
}

///|
async test "a refused upgrade or add writes nothing" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove(root))
  let refused = (answer : @setup.Answer) => {
    guard answer is Refused(faults) else {
      fail("not refused: \{ToJson::to_json(answer).stringify()}")
    }
    faults.map(f => ToJson::to_json(f).stringify())
  }
  // Each refusal skeleton_test judges, on a tool whose record it reaches.
  let dir = fresh(root, name="x")
  let before = snapshot(dir)
  for
    refusal in [
      ("billing", "unknown_capability"),
      ("session", "needs_capability"),
      ("operators", "needs_capability"),
    ] {
    let faults = refused(
      @setup.add(refusal.0, dir, dry_run=false, strict=false),
    )
    assert_true(faults[0].contains("\"\{refusal.1}\""), msg=faults[0])
    assert_eq(snapshot(dir), before)
  }
  guard @setup.add("db", dir, dry_run=false, strict=false) is Upgraded(_, ..) else {
    fail("add db refused")
  }
  let before = snapshot(dir)
  let faults = refused(@setup.add("postgres", dir, dry_run=false, strict=false))
  assert_true(faults[0].contains("\"one_store\""), msg=faults[0])
  assert_eq(snapshot(dir), before)
  // A record of a newer skeleton, and none.
  @fs.write_text(
    "\{dir}/tide-cli.toml",
    "name = \"x\"\nskeleton = \{@skeleton.VERSION + 1}\n",
    create_mode=CreateOrTruncate,
  )
  let before = snapshot(dir)
  let faults = refused(@setup.upgrade(dir, dry_run=false))
  assert_true(faults[0].contains("\"newer_skeleton\""), msg=faults[0])
  assert_eq(snapshot(dir), before)
  @fs.remove("\{dir}/tide-cli.toml")
  before.remove("tide-cli.toml")
  let faults = refused(@setup.upgrade(dir, dry_run=false))
  assert_true(faults[0].contains("\"no_skeleton\""), msg=faults[0])
  assert_eq(snapshot(dir), before)
  // A directory that is not there is not made.
  let none = "\{root}/none"
  let _ = refused(@setup.upgrade(none, dry_run=false))
  let _ = refused(@setup.add("db", none, dry_run=false, strict=false))
  assert_true(!@fs.exists(none))
}
