///|
/// A tool `name` as `tide-cli new` writes it, its files alone (no program
/// run there), in a directory of its own under `root`.
async fn fresh(root : String, name~ : String = "plans") -> String {
  let dir = "\{root}/\{name}"
  for file in @skeleton.files(name) {
    let path = "\{dir}/\{file.0}"
    if path.rev_find("/") is Some(i) {
      @fs.mkdir(path[:i], recursive=true, allow_existing=true)
    }
    @fs.write_text(path, file.1, create_mode=CreateOrTruncate)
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
async test "tide-cli doctor finds no drift in a tool fresh from tide-cli new" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = "\{root}/plans"
  let (code, out, _) = tide_cli(["new", "plans", "--dir", dir])
  assert_eq(code, 0, msg=out)
  let answer = doctor(dir)
  assert_eq(rules(answer), [], msg=Json::object(answer).stringify())
  assert_eq(answer.get("unchecked"), Some(Json::array([])))
  let (code, out, _) = tide_cli(["next", "--dir", dir])
  assert_eq(code, 0)
  assert_eq(object(out).get("task"), Some(Json::null()), msg=out)
}

///|
async test "tide-cli doctor finds a skeleton file edited under its header" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  @fs.write_text("\{dir}/core/core.mbt", "\n///|\nlet x = 1\n", append=true)
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["edited"])
  assert_true(answer[0].1.contains("`core/core.mbt`"), msg=answer[0].1)
  assert_true(
    answer[0].2.has_prefix("make it the tool's own by deleting its header line"),
    msg=answer[0].2,
  )
}

///|
async test "tide-cli doctor finds a skeleton file an older skeleton wrote" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  // help/help.mbt as skeleton 0 wrote it, its hash holding: a block more.
  let path = "help/help.mbt"
  let ours = @skeleton.unheaded(path, @fs.read_text("\{dir}/\{path}")).unwrap().1
  let older = @skeleton.headed(path, ours + "\n///|\nlet older = 1\n").replace(
    old="skeleton \{@skeleton.VERSION},",
    new="skeleton 0,",
  )
  @fs.write_text("\{dir}/\{path}", older, create_mode=CreateOrTruncate)
  // core/old.mbt, a file of an older skeleton's this one does not write.
  @fs.write_text(
    "\{dir}/core/old.mbt",
    @skeleton.headed("core/old.mbt", "///|\nlet old = 1\n"),
  )
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["skeleton", "skeleton"])
  assert_eq(
    answer[0].1,
    "`core/old.mbt` is headed as skeleton \{@skeleton.VERSION}'s, and this tide-cli's skeleton \{@skeleton.VERSION} writes no such file",
  )
  assert_eq(
    answer[1].1,
    "`help/help.mbt` is as skeleton 0 wrote it, not as this tide-cli's skeleton \{@skeleton.VERSION} writes it",
  )
  assert_eq(
    answer[1].2,
    "run `tide-cli upgrade`, which writes it as this tide-cli does",
  )
}

///|
async test "tide-cli doctor finds no gate.sh" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  @fs.remove("\{dir}/gate.sh")
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["gate"])
  assert_true(answer[0].2.contains("`tide-cli help gate`"), msg=answer[0].2)
}

///|
async test "tide-cli doctor finds each step gate.sh lacks" {
  for
    step in [
      ("moon fmt --check", "moon fmt --check"),
      ("moon check --deny-warn", "moon check --deny-warn --target native"),
      ("moon prove", "moon prove"),
      ("slimfit check", "slimfit check"),
      ("moon build --release", "moon build --target native --release"),
      ("docfit check", "docfit check"),
      ("truefit check", "truefit check"),
    ] {
    let root = scratch()
    defer @async.protect_from_cancel(() => remove_scratch(root))
    let dir = fresh(root)
    own(dir, "gate.sh", gate => {
      assert_true(gate.contains("\n\{step.1}\n"), msg=step.1) catch {
        _ => ()
      }
      gate.replace(old="\n\{step.1}\n", new="\n")
    })
    let answer = found(doctor(dir))
    assert_eq(answer, [
      (
        "gate_step",
        // The skeleton's gate asks truefit its version before its check.
        if step.0 == "truefit check" {
          "`gate.sh` does not run `truefit check`: it only asks `truefit --version`"
        } else {
          "`gate.sh` does not run `\{step.0}`"
        },
        "add `\{step.0}` to `gate.sh` where `tide-cli help gate` places it",
      ),
    ])
  }
}

///|
async test "tide-cli doctor finds a .moon-version an older skeleton wrote, which nothing reads" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  @fs.write_text(
    "\{dir}/.moon-version",
    "moon 0.1.20261126 (ccd306a 2026-11-26)\n",
  )
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["toolchain"])
  assert_true(answer[0].2.contains("delete `.moon-version`"), msg=answer[0].2)
}

///|
async test "tide-cli doctor finds an idle line that does not source scripts/moon-path" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  // factorium.toml as skeleton 13 wrote it, a seed upgrade never rewrites.
  let factorium = @fs.read_text("\{dir}/factorium.toml")
  @fs.write_text(
    "\{dir}/factorium.toml",
    factorium.replace(old=". scripts/moon-path && ", new=""),
    create_mode=CreateOrTruncate,
  )
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["toolchain"])
  assert_true(answer[0].1.contains("`[idle] tasks`"), msg=answer[0].1)
  assert_true(
    answer[0].2.contains("start `tasks` with `. scripts/moon-path && `"),
    msg=answer[0].2,
  )
}

///|
async test "tide-cli doctor finds a truefit.toml that lists its tests by running moon test" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  // truefit.toml as skeleton 21 wrote it, a seed upgrade never rewrites.
  let truefit = @fs.read_text("\{dir}/truefit.toml")
  @fs.write_text(
    "\{dir}/truefit.toml",
    truefit.replace(
      old="tests = \"scripts/test-names.sh\"",
      new="tests = \". scripts/moon-path && moon test --target native -v 2>&1 | sed -n p\"",
    ),
    create_mode=CreateOrTruncate,
  )
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["tests"])
  assert_true(
    answer[0].2.contains("`tests = \"scripts/test-names.sh\"`"),
    msg=answer[0].2,
  )
}

///|
async test "tide-cli doctor finds no doctor command" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  for path in ["cmd/main/main.mbt", "core/request.mbt"] {
    own(dir, path, text => text.replace_all(old="\"doctor\"", new="\"status\""))
  }
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["doctor"])
  assert_true(answer[0].2.contains("add a `doctor` command"), msg=answer[0].2)
}

///|
async test "tide-cli doctor finds a --version not stamped" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  own(dir, "cmd/main/moon.pkg", pkg => {
    let at = pkg.find("// `--version`").unwrap_or(pkg.length())
    pkg[:at].to_owned()
  })
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["version"])
  assert_true(answer[0].2.has_prefix("stamp `--version`"), msg=answer[0].2)
}

///|
async test "tide-cli doctor finds the help library and the output contract unused" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  for path in ["cmd/main/moon.pkg", "core/moon.pkg"] {
    own(dir, path, pkg => {
      pkg
      .replace(old="  \"plans/help\",\n", new="")
      .replace(old="  \"plans/output\",\n", new="")
    })
  }
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["help", "output"])
  assert_true(answer[0].2.contains("tide-cli's help package"), msg=answer[0].2)
  assert_true(
    answer[1].2.contains("tide-cli's output package"),
    msg=answer[1].2,
  )
}

///|
async test "tide-cli doctor finds no README and no skill" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  @fs.remove("\{dir}/README.md")
  @fs.remove("\{dir}/skills/plans/SKILL.md")
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["readme", "skill"])
  assert_true(answer[0].2.has_prefix("write `README.md`"), msg=answer[0].2)
  assert_true(
    answer[1].2.has_prefix("write `skills/plans/SKILL.md`"),
    msg=answer[1].2,
  )
}

///|
async test "tide-cli doctor finds a tool's .agent-cli-rev not this tide-cli's pin" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  let pinned = @fs.read_text(".agent-cli-rev").trim().to_owned()
  @fs.write_text("\{dir}/.agent-cli-rev", "\{pinned}\n")
  assert_eq(rules(doctor(dir)), [])
  @fs.write_text(
    "\{dir}/.agent-cli-rev",
    "0".repeat(40) + "\n",
    create_mode=CreateOrTruncate,
  )
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["agent_cli_rev"])
  assert_true(
    answer[0].1.contains("this tide-cli pins \{pinned}"),
    msg=answer[0].1,
  )
  assert_true(
    answer[0].2.contains("write \{pinned} to `.agent-cli-rev`"),
    msg=answer[0].2,
  )
}

///|
/// Runs git in `dir`, kept from the user's config and any enclosing repo.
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
async test "tide-cli doctor finds agent-cli newer than tide-cli's own pin" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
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
  // A repository, as slimfit, which doctor asks, reads only one.
  git(dir, ["init", "--quiet"]) |> ignore
  @fs.write_text("\{dir}/moon.mod", "name = \"sunfmin/tide-cli\"\n")
  @fs.write_text("\{dir}/.agent-cli-rev", "0".repeat(40) + "\n")
  let env = { "TIDE_CLI_AGENT_CLI": agent_cli }
  let answer = found(doctor(dir, env~)).filter(f => f.0.has_prefix("agent_cli"))
  assert_eq(answer.length(), 1)
  assert_eq(answer[0].0, "agent_cli")
  assert_eq(
    answer[0].1,
    "agent-cli's newest commit is \{newest}; `.agent-cli-rev` pins \{"0".repeat(40)}",
  )
  assert_true(
    answer[0].2.contains("write \{newest} to `.agent-cli-rev`"),
    msg=answer[0].2,
  )
  // At the newest commit, no finding.
  @fs.write_text("\{dir}/.agent-cli-rev", newest, create_mode=CreateOrTruncate)
  assert_true(
    !rules(doctor(dir, env~)).iter().any(r => r.has_prefix("agent_cli")),
  )
  // agent-cli unread: unchecked, and no finding.
  let answer = doctor(dir, env={ "TIDE_CLI_AGENT_CLI": "\{root}/none" })
  assert_true(!rules(answer).iter().any(r => r.has_prefix("agent_cli")))
  guard answer.get("unchecked") is Some(Array([String(why)])) else {
    fail(Json::object(answer).stringify())
  }
  assert_true(why.has_prefix("agent_cli: "), msg=why)
}

///|
/// `agent-cli next --all`'s answer, as agent-cli 0.1.34 printed it: the
/// form factorium's idle work reads.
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
/// The answers an idle run's output lists, read as factorium reads them:
/// the version lines, then a JSON object from the first line that starts
/// with `{`.
fn idle_answer(said : String) -> Json raise {
  guard said.find("\n{") is Some(at) else { fail("no JSON line: \{said}") }
  @json.parse(said[at + 1:].to_owned())
}

///|
async test "tide-cli next --all answers in the form of agent-cli's, which factorium's idle reads" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  @fs.remove("\{dir}/README.md")
  @fs.write_text("\{dir}/core/core.mbt", "\n///|\nlet x = 1\n", append=true)
  @fs.write_text("\{dir}/help/help.mbt", "\n///|\nlet x = 1\n", append=true)
  let (_, version, _) = tide_cli(["--version"])
  let (code, out, err) = tide_cli(["next", "--all", "--dir", dir])
  assert_eq((code, err), (0, ""))
  let ours = idle_answer(version + out)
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
      Json::array([Json::string("core/core.mbt"), Json::string("help/help.mbt")]),
    ),
  )
  assert_eq(
    answer.get("counts"),
    Some({ "drift-edited": Json::number(2), "drift-readme": Json::number(1) }),
  )
  // Without --all, the first task alone.
  let (_, out, _) = tide_cli(["next", "--dir", dir])
  assert_eq(object(out).get("task"), Some(tasks[0]))
}

///|
async test "tide-cli doctor finds a tool without its release" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  @fs.remove("\{dir}/packaging/release.sh")
  own(dir, "gate.sh", gate => {
    gate.replace(old="\npackaging/release.sh dry\n", new="\n")
  })
  let factorium = @fs.read_text("\{dir}/factorium.toml")
  let cut = factorium.find("\n# A release:").unwrap()
  @fs.write_text(
    "\{dir}/factorium.toml",
    factorium[:cut + 1].to_owned(),
    create_mode=CreateOrTruncate,
  )
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["release", "release", "release"])
  assert_true(
    answer[0].1.contains("no `packaging/release.sh`"),
    msg=answer[0].1,
  )
  assert_true(answer[0].2.contains("`tide-cli upgrade`"), msg=answer[0].2)
  assert_true(answer[1].1.contains("no `[cut]`"), msg=answer[1].1)
  assert_true(answer[1].2.contains("`sunfmin/tap/plans`"), msg=answer[1].2)
  assert_true(
    answer[2].1.contains("`packaging/release.sh dry`"),
    msg=answer[2].1,
  )
}

///|
async test "tide-cli doctor's fix of an edited capability file, followed, writes the skeleton's as the tool's capabilities have it" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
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
}

///|
async test "tide-cli next answers what doctor left unchecked offline, exit 0, and --strict exits apart; a tool's own is never read" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  // tide-cli's own repository, agent-cli unreadable: offline.
  let dir = "\{root}/tide-cli"
  @fs.mkdir(dir)
  git(dir, ["init", "--quiet"]) |> ignore
  @fs.write_text("\{dir}/moon.mod", "name = \"sunfmin/tide-cli\"\n")
  @fs.write_text("\{dir}/.agent-cli-rev", "0".repeat(40) + "\n")
  let offline = { "TIDE_CLI_AGENT_CLI": "\{root}/none" }
  guard doctor(dir, env=offline).get("unchecked") is Some(Array([String(why)])) else {
    fail("nothing unchecked")
  }
  let (code, out, err) = tide_cli(["next", "--all", "--dir", dir], env=offline)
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
  assert_eq(object(out).get("unchecked"), Some([Json::string(why)]))
  // Without --all, the keys of every `next`.
  let (code, out, _) = tide_cli(["next", "--dir", dir], env=offline)
  assert_eq(code, 0)
  assert_eq(keys(Json::object(object(out))), ["by", "next", "task", "counts"])
  // A tool's own: agent-cli is never read, so nothing is unchecked
  // whatever agent-cli is, and --strict changes nothing.
  let tool = fresh(root)
  git(tool, ["init", "--quiet"]) |> ignore
  let (code, out, _) = tide_cli(
    ["next", "--all", "--strict", "--dir", tool],
    env=offline,
  )
  assert_eq(code, 0, msg=out)
  assert_eq(keys(Json::object(object(out))), ["by", "next", "tasks", "counts"])
  @fs.remove("\{tool}/README.md")
  let (code, out, _) = tide_cli(["next", "--all", "--dir", tool], env=offline)
  assert_eq(code, 0, msg=out)
  assert_eq(keys(Json::object(object(out))), ["by", "next", "tasks", "counts"])
  assert_eq(doctor(tool, env=offline).get("unchecked"), Some(Json::array([])))
}
