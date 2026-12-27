///|
/// A tool `name` as `tide-cli new` writes it, its files alone, each script
/// executable (no program run there), in a directory of its own under
/// `root`.
async fn fresh(root : String, name~ : String = "plans") -> String {
  let dir = "\{root}/\{name}"
  for file in @skeleton.files(name) {
    let path = "\{dir}/\{file.0}"
    if path.rev_find("/") is Some(i) {
      @fs.mkdir(path[:i], recursive=true, allow_existing=true)
    }
    @fs.write_text(
      path,
      file.1,
      create_mode=CreateOrTruncate,
      permission=if file.2 { 0o755 } else { 0o644 },
    )
  }
  dir
}

///|
/// Makes the skeleton's file at `path` the tool's own, its header deleted,
/// then rewrites what it holds with `edit`.
async fn own(dir : String, path : String, edit : (String) -> String) -> Unit {
  let text = @fs.read_text("\{dir}/\{path}")
  let body = match @skeleton.unheaded(path, text) {
    Some((_, body)) => body
    None => text
  }
  @fs.write_text("\{dir}/\{path}", edit(body), create_mode=CreateOrTruncate)
}

///|
/// What `tide-cli doctor --dir <dir>` answers, with `env` added.
async fn doctor(
  dir : String,
  env~ : Map[String, String] = Map([]),
) -> Map[String, Json] {
  let (code, out, err) = tide_cli(["doctor", "--dir", dir], env~)
  assert_eq((code, err), (0, ""), msg=out)
  object(out)
}

///|
/// Each finding of a doctor's answer: its rule, its finding and its fix.
fn found(answer : Map[String, Json]) -> Array[(String, String, String)] raise {
  guard answer.get("findings") is Some(Array(findings)) else {
    fail("no findings: \{Json::object(answer).stringify()}")
  }
  findings.map(f => {
    guard f is Object(f) &&
      f.get("rule") is Some(String(rule)) &&
      f.get("finding") is Some(String(finding)) &&
      f.get("fix") is Some(String(fix)) else {
      fail("not a finding: \{f.stringify()}")
    }
    (rule, finding, fix)
  })
}

///|
/// The rules of the findings of `answer`.
fn rules(answer : Map[String, Json]) -> Array[String] raise {
  found(answer).map(f => f.0)
}

///|
/// `agent-cli next --all`'s answer, as agent-cli 0.1.34 printed it.
let agent_cli_next : String =
  #|{"by":"agent-cli 0.1.34","counts":{"drift-record":1},"next":"do each task by its steps, then check its accept and commit","tasks":[{"accept":"`agent-cli doctor` answers no `record` finding of these files","evidence":["no agent-cli.toml records the tool's choices and departures"],"files":["agent-cli.toml"],"kind":"drift-record","steps":"write agent-cli.toml: `name = \"<name>\"`, `with = [<capabilities>]`, `release = true` or `false`, and a `[[departure]]` with `rule` and `adr` for each rule the tool keeps otherwise, as `agent-cli help alignment` says; then run the gate and commit","summary":"no agent-cli.toml records the tool's choices and departures"}]}

///|
/// The keys of a JSON object, in order.
fn keys(json : Json) -> Array[String] raise {
  guard json is Object(object) else {
    fail("not an object: \{json.stringify()}")
  }
  let keys = object.keys().collect()
  keys.sort()
  keys
}

///|
async test "tide-cli next --all answers in the form of agent-cli's" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root)
    @fs.remove("\{dir}/README.md")
    @fs.write_text("\{dir}/core/core.mbt", "\n///|\nlet x = 1\n", append=true)
    @fs.write_text("\{dir}/help/help.mbt", "\n///|\nlet x = 1\n", append=true)
    let (_, version, _) = tide_cli(["--version"], words=true)
    let (code, out, err) = tide_cli(["next", "--all", "--dir", dir])
    assert_eq((code, err), (0, ""))
    let ours = @json.parse(out)
    let theirs = @json.parse(agent_cli_next)
    assert_eq(keys(ours), keys(theirs))
    guard ours is Object(answer) &&
      answer.get("tasks") is Some(Array(tasks)) &&
      theirs is Object(their) &&
      their.get("tasks") is Some(Array(their_tasks)) else {
      fail(out)
    }
    assert_eq(answer.get("by"), Some(Json::string(version.trim().to_owned())))
    for task in tasks {
      assert_eq(keys(task), keys(their_tasks[0]))
      guard task is Object(task) &&
        task.get("kind") is Some(String(kind)) &&
        task.get("files") is Some(Array(files)) else {
        fail(out)
      }
      assert_true(kind.has_prefix("drift-"), msg=kind)
      assert_true(files.iter().all(f => f is String(_)), msg=out)
    }
    // One task per rule: both edited files are one.
    let field = (task : Json, key : String) => {
      guard task is Object(task) else { None }
      task.get(key)
    }
    assert_eq(tasks.map(t => field(t, "kind")), [
      Some(Json::string("drift-edited")),
      Some(Json::string("drift-readme")),
    ])
    assert_eq(
      field(tasks[0], "files"),
      Some(
        Json::array([
          Json::string("core/core.mbt"),
          Json::string("help/help.mbt"),
        ]),
      ),
    )
    assert_eq(
      answer.get("counts"),
      Some({ "drift-edited": Json::number(2), "drift-readme": Json::number(1) }),
    )
    // Without --all, the first task alone.
    let (_, out, _) = tide_cli(["next", "--dir", dir])
    assert_eq(object(out).get("task"), Some(tasks[0]))
  })
}

///|
async test "tide-cli next --plan prints the tasks of --all as a ringmaster plan or nothing" {
  guard @scripts.Bench::new() is Some(bench) else { return }
  defer @async.protect_from_cancel(() => bench.remove())
  let dir = fresh(bench.root)
  bench.program("slimfit", "#!/bin/sh\necho '{\"findings\":[]}'\n")
  let env = { "PATH": "\{bench.root}/bin:/usr/bin:/bin" }
  let args = ["next", "--plan", "--dir", dir]
  assert_eq(tide_cli(args, env~, words=true), (0, "", ""))
  @fs.remove("\{dir}/README.md")
  for path in ["core/core.mbt", "help/help.mbt"] {
    @fs.write_text("\{dir}/\{path}", "// edited\n", append=true)
  }
  let (code, out, err) = tide_cli(args, env~, words=true)
  assert_eq((code, err), (0, ""), msg=out)
  assert_eq(tide_cli([..args, "--all"], env~), (code, out, err))
  let blocks = out.split("\n\n=== ").collect()
  assert_eq(blocks.length(), 2, msg=out)
  assert_true(
    blocks[0].has_prefix(
      "=== drift-edited\nfiles: core/core.mbt, help/help.mbt\nkind: drift-edited\n\n",
    ),
    msg=out,
  )
  assert_true(
    blocks[1].has_prefix(
      "drift-readme\nfiles: README.md\nkind: drift-readme\n\n",
    ),
    msg=out,
  )
  let (_, json, _) = tide_cli(["next", "--all", "--dir", dir], env~)
  guard object(json).get("tasks") is Some(Array(tasks)) else { fail(json) }
  assert_eq(tasks.length(), blocks.length())
  for i, task in tasks {
    guard task is Object(task) &&
      task.get("steps") is Some(String(steps)) &&
      task.get("accept") is Some(String(accept)) &&
      task.get("evidence") is Some(Array(evidence)) else {
      fail(json)
    }
    let block = blocks[i]
    assert_true(block.contains("Read `tide-cli doctor --help`"), msg=out)
    assert_true(block.contains(steps) && block.contains(accept), msg=out)
    for finding in evidence {
      guard finding is String(finding) else { fail(json) }
      assert_true(block.contains(finding), msg=out)
    }
  }
  assert_true(!out.contains("run `./gate.sh`"), msg=out)
}

///|
async test "tide-cli doctor's fix of an edited capability file, followed, writes the skeleton's as the tool's capabilities have it" {
  @scratch.with_dir("new", async fn(root) {
    for
      case in [
        ("jobs", ["jobs/jobs.mbt", "core/core.mbt"]),
        ("postgres", ["postgres/postgres.mbt", "core/core.mbt"]),
      ] {
      let (capability, paths) = case
      let dir = fresh(root, name=capability)
      let (code, out, _) = tide_cli(["add", capability, "--dir", dir])
      assert_eq(code, 0, msg=out)
      let theirs = snapshot(dir)
      for path in paths {
        @fs.write_text("\{dir}/\{path}", "// mine\n", append=true)
      }
      let findings = found(doctor(dir))
      assert_eq(findings.map(f => f.0), ["edited", "edited"])
      // Each fix's commands, run as written in a directory of their own.
      let other = "\{root}/\{capability}-scratch"
      let commands = commands_of(findings[0].2, [("<scratch>", other)])
      assert_eq(commands, commands_of(findings[1].2, [("<scratch>", other)]))
      assert_eq(commands[0], ["new", capability, "--dir", other])
      // `new` as its files alone (`fresh`): its programs are not what this
      // test reads.
      @fs.mkdir(other)
      for file in @skeleton.files(capability) {
        let path = "\{other}/\{file.0}"
        if path.rev_find("/") is Some(i) {
          @fs.mkdir(path[:i], recursive=true, allow_existing=true)
        }
        @fs.write_text(path, file.1, create_mode=CreateOrTruncate)
      }
      for command in commands[1:] {
        let (code, out, _) = tide_cli(command)
        assert_eq(code, 0, msg="\{command.join(" ")}: \{out}")
      }
      for path in paths {
        assert_eq(@fs.read_text("\{other}/\{path}"), theirs[path], msg=path)
      }
    }
  })
}

///|
async test "tide-cli next answers what doctor left unchecked offline, exit 0, and --strict exits apart" {
  @scratch.with_dir("new", async fn(root) {
    // tide-cli's own repository, agent-cli unreadable: offline.
    let dir = "\{root}/tide-cli"
    @fs.mkdir(dir)
    git(dir, ["init", "--quiet"]) |> ignore
    @fs.write_text("\{dir}/moon.mod", "name = \"sunfmin/tide-cli\"\n")
    @fs.write_text("\{dir}/.agent-cli-rev", "0".repeat(40) + "\n")
    let offline = { "TIDE_CLI_AGENT_CLI": "\{root}/none" }
    // On hosts without slimfit, doctor also reports that missing check.
    guard doctor(dir, env=offline).get("unchecked") is Some(Array(unchecked)) &&
      unchecked
      .iter()
      .find_first(u => u is String(s) && s.has_prefix("agent_cli: "))
      is Some(String(why)) else {
      fail("agent_cli must be unchecked offline")
    }
    let (code, out, err) = tide_cli(
      ["next", "--all", "--dir", dir],
      env=offline,
    )
    assert_eq((code, err), (0, ""), msg=out)
    let answer = object(out)
    // The keys of every `next --all`, offline or not, drift or none.
    assert_eq(keys(Json::object(answer)), ["by", "next", "tasks", "counts"])
    guard answer.get("next") is Some(String(next)) else { fail(out) }
    assert_true(!next.contains("nothing to do"), msg=next)
    assert_true(next.contains(why), msg=next)
    assert_true(answer.get("tasks") is Some(Array(_)), msg=out)
    let (code, out, _) = tide_cli(
      ["next", "--all", "--strict", "--dir", dir],
      env=offline,
    )
    assert_eq(code, @drift.UNCHECKED, msg=out)
    assert_true(object(out).get("error") is Some(String(_)), msg=out)
    assert_eq(object(out).get("unchecked"), Some(Json::array(unchecked)))
    // A diagnostic must not become a task. Strict sends no partial plan.
    let args = ["next", "--plan", "--dir", dir]
    let (code, plan, err) = tide_cli(args, env=offline, words=true)
    assert_eq(code, 0)
    assert_true(plan.has_prefix("=== ") && !plan.contains(why), msg=plan)
    assert_true(err.contains(why), msg=err)
    let (code, plan, err) = tide_cli(
      [..args, "--strict"],
      env=offline,
      words=true,
    )
    assert_eq((code, plan), (@drift.UNCHECKED, ""))
    assert_true(err.contains(why), msg=err)
    // Without --all, the keys of every `next`.
    let (code, out, _) = tide_cli(["next", "--dir", dir], env=offline)
    assert_eq(code, 0)
    assert_eq(keys(Json::object(object(out))), ["by", "next", "task", "counts"])
  })
}
