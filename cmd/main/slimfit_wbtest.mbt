///|
/// Runs `script` under `/bin/sh -c` in the tool at `dir` on `bench`, each
/// program a tool's gate and `[idle]` run a `@scripts.recorder` and the
/// toolchain held: what it printed, and each program it ran with its
/// arguments, in order.
async fn recorded(
  bench : @scripts.Bench,
  dir : String,
  script : String,
) -> (String, Array[String]) {
  bench.hold_moon()
  for program in ["slimfit", "docfit", "truefit", "tide-cli"] {
    bench.program(program, @scripts.recorder)
  }
  // The release's own steps are tested beside it (scripts/): here it is a
  // step. Removed first: a file rewritten keeps its mode.
  @fs.remove("\{dir}/packaging/release.sh")
  @fs.write_text(
    "\{dir}/packaging/release.sh",
    @scripts.recorder,
    permission=0o755,
  )
  bench.clear_log()
  let ran = bench.run(script, cwd=dir)
  assert_eq(ran.code, 0, msg=ran.err)
  (ran.out, bench.log())
}

///|
async test "a new tool's gate runs each step, slimfit check among them, as tide-cli doctor reads it" {
  guard @scripts.Bench::new() is Some(bench) else { return }
  defer @async.protect_from_cancel(() => bench.remove())
  let dir = fresh(bench.root)
  let (_, ran) = recorded(bench, dir, "sh gate.sh")
  for
    step in [
      "moon fmt --check", "moon check --deny-warn --target native", "moon prove",
      "slimfit check", "release.sh dry", "moon build --target native --release",
      "docfit check", "truefit check",
    ] {
    assert_true(ran.contains(step), msg="\{step} not in \{ran.join(" | ")}")
  }
  // Printed in place of run: the gate does not run it, and doctor says so.
  own(dir, "gate.sh", gate => {
    gate.replace(old="\nslimfit check\n", new="\necho \"slimfit check\"\n")
  })
  let (_, ran) = recorded(bench, dir, "sh gate.sh")
  assert_true(
    !ran.iter().any(line => line.has_prefix("slimfit")),
    msg=ran.join("\n"),
  )
  assert_eq(found(doctor(dir)), [
    (
      "gate_step", "`gate.sh` does not run `slimfit check`: it only prints it (`echo slimfit check`)",
      "add `slimfit check` to `gate.sh` where `tide-cli help gate` places it",
    ),
  ])
  let (code, out, _) = tide_cli(["next", "--strict", "--all", "--dir", dir])
  assert_true(code == 0 || code == @drift.UNCHECKED, msg=out)
  assert_true(out.contains("\"kind\":\"drift-gate_step\""), msg=out)
  // Asked only its help: slimfit runs, but only to print it; doctor says
  // so, and next answers it, exit 0.
  own(dir, "gate.sh", gate => {
    gate.replace(
      old="\necho \"slimfit check\"\n",
      new="\nslimfit check --help\n",
    )
  })
  let (_, ran) = recorded(bench, dir, "sh gate.sh")
  assert_eq(ran.filter(line => line.has_prefix("slimfit")), [
    "slimfit check --help",
  ])
  assert_eq(found(doctor(dir)), [
    (
      "gate_step", "`gate.sh` does not run `slimfit check`: it only asks `slimfit check --help`",
      "add `slimfit check` to `gate.sh` where `tide-cli help gate` places it",
    ),
  ])
  let (code, out, _) = tide_cli(["next", "--all", "--dir", dir])
  assert_eq(code, 0, msg=out)
  assert_true(out.contains("\"kind\":\"drift-gate_step\""), msg=out)
}

///|
async test "a new tool's idle line runs each fit's next and tide-cli's under the daemon's PATH, versions before the JSON" {
  guard @scripts.Bench::new() is Some(bench) else { return }
  defer @async.protect_from_cancel(() => bench.remove())
  let dir = fresh(bench.root)
  let (said, ran) = recorded(bench, dir, idle_tasks(dir))
  let runs = ran.filter(line => !line.has_prefix("moon"))
  assert_eq(runs, [
    "tide-cli --version", "slimfit --version", "truefit --version", "docfit --version",
    "slimfit next --all --sample 5", "truefit next --all", "docfit next --all", "tide-cli next --all",
  ])
  // The version lines first, then the JSON each next answers.
  let lines = said.split("\n").collect()
  guard lines.search_by(line => line.has_prefix("{")) is Some(first) else {
    fail(said)
  }
  assert_eq(first, 4, msg=said)
  // Its next dropped, the version kept: not run, and doctor says so.
  let factorium = @fs.read_text("\{dir}/factorium.toml")
  @fs.write_text(
    "\{dir}/factorium.toml",
    factorium.replace(old=" && slimfit next --all --sample 5", new=""),
    create_mode=CreateOrTruncate,
  )
  let (_, ran) = recorded(bench, dir, idle_tasks(dir))
  assert_true(!ran.iter().any(line => line.has_prefix("slimfit next")))
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["idle"])
  assert_eq(
    answer[0].1,
    "`factorium.toml`'s `[idle] tasks` does not run `slimfit next`: it only asks `slimfit --version`, so factorium files none of its tasks",
  )
  // Asked only its help: the same, and next answers it, exit 0.
  @fs.write_text(
    "\{dir}/factorium.toml",
    factorium.replace(
      old=" && slimfit next --all --sample 5",
      new=" && slimfit next --help",
    ),
    create_mode=CreateOrTruncate,
  )
  let (_, ran) = recorded(bench, dir, idle_tasks(dir))
  assert_eq(ran.filter(line => line.has_prefix("slimfit next")), [
    "slimfit next --help",
  ])
  let answer = found(doctor(dir))
  assert_eq(answer.map(f => f.0), ["idle"])
  assert_eq(
    answer[0].1,
    "`factorium.toml`'s `[idle] tasks` does not run `slimfit next`: it only asks `slimfit next --help`, so factorium files none of its tasks",
  )
  let (code, out, _) = tide_cli(["next", "--all", "--dir", dir])
  assert_eq(code, 0, msg=out)
  assert_true(out.contains("\"kind\":\"drift-idle\""), msg=out)
  // Put back, the task is gone.
  @fs.write_text(
    "\{dir}/factorium.toml",
    factorium,
    create_mode=CreateOrTruncate,
  )
  assert_eq(rules(doctor(dir)), [])
}

///|
async test "a new tool's gate and idle line remove each scratch directory whose maker ended, green, red or ended by SIGTERM, and no other" {
  guard @scripts.Bench::new() is Some(bench) else { return }
  defer @async.protect_from_cancel(() => bench.remove())
  let dir = fresh(bench.root)
  // A prefix of this run's own, none another's begins: a gate beside this
  // one, sweeping `plans-*`, removes nothing of it.
  let prefix = "sweep-\{bench.root.split(".").last().unwrap_or("")}-"
  own(dir, "scratch/scratch.mbt", text => {
    text.replace(old="\"plans-\"", new="\"\{prefix}\"")
  })
  recorded(bench, dir, "sh gate.sh") |> ignore
  let ended = bench.run("echo $$", cwd=dir).out.trim().to_owned()
  let running = bench.run("echo $PPID", cwd=dir).out.trim().to_owned()
  let left = "/tmp/\{prefix}left.\{ended}.a1"
  let live = "/tmp/\{prefix}live.\{running}.b2"
  defer @async.protect_from_cancel(() => {
    bench.run("rm -rf /tmp/\{prefix}*", cwd=dir) |> ignore
  })
  @fs.mkdir(live)
  for script in ["sh gate.sh", idle_tasks(dir)] {
    for
      ending in [
        (0, ""),
        (1, "mkdir /tmp/\{prefix}killed.$$.c3; exit 1"),
        (143, "mkdir /tmp/\{prefix}killed.$$.c3; kill -TERM $PPID"),
      ] {
      let (code, tests) = ending
      // slimfit's tests, killed: their directory is left.
      bench.program(
        "slimfit",
        "#!/bin/sh\n[ \"$1\" != --version ] || exit 0\n\{tests}\n",
      )
      @fs.mkdir(left)
      let ran = bench.run(script, cwd=dir)
      assert_eq(ran.code, code, msg="\{script}\n\{ran.err}")
      let held = bench.run("ls -d /tmp/\{prefix}*", cwd=dir).out
      assert_eq(held, "\{live}\n", msg="\{script}, exit \{code}\n\{ran.err}")
    }
  }
}

///|
/// What `tide-cli next --strict --all --dir <dir>` answers, and its exit.
async fn strict_next(dir : String) -> (Int32, Map[String, Json]) {
  let (code, out, _) = tide_cli(["next", "--strict", "--all", "--dir", dir])
  (code, object(out))
}

///|
/// The kinds of the tasks of a `next --all` answer.
fn kinds(answer : Map[String, Json]) -> Array[String] {
  guard answer.get("tasks") is Some(Array(tasks)) else { return [] }
  tasks.filter_map(task => {
    guard task is Object(task) && task.get("kind") is Some(String(kind)) else {
      return None
    }
    Some(kind)
  })
}

///|
/// Whether `doctor`'s `answer` meets the `accept` of a task of rule `code`
/// on `files`, as its words say: no finding of that rule on those files,
/// and no `unchecked` entry of that rule.
fn accepted(
  answer : Map[String, Json],
  code : String,
  files : Array[String],
) -> Bool raise {
  guard answer.get("findings") is Some(Array(findings)) &&
    answer.get("unchecked") is Some(Array(unchecked)) else {
    fail(Json::object(answer).stringify())
  }
  !findings.any(f => {
    f is Object(f) &&
    f.get("rule") is Some(String(rule)) &&
    rule == code &&
    f.get("files") is Some(Array(of)) &&
    of.any(p => p is String(p) && files.contains(p))
  }) &&
  !unchecked.any(why => why is String(why) && why.has_prefix("\{code}: "))
}

///|
async test "a lost slimfit.toml or baseline is a task, taken back from git, never rebuilt; upgrade names it missing" {
  if !fits_here() {
    println("not run: no slimfit on this host")
    return
  }
  @scratch.with_dir("new", async fn(root) {
    let dir = "\{root}/plans"
    let (code, out, _) = tide_cli(["new", "plans", "--dir", dir])
    assert_eq(code, 0, msg=out)
    ignore(
      git(dir, [
        "-c", "user.name=t", "-c", "user.email=t@t", "commit", "--quiet", "-m", "new",
      ]),
    )
    let baseline = @fs.read_text("\{dir}/.slimfit/baseline.json")
    // Complete: no finding, nothing unchecked.
    let (code, answer) = strict_next(dir)
    assert_eq((code, kinds(answer)), (0, []))
    // A baseline deleted: a task whose fix takes back the committed one.
    @fs.remove("\{dir}/.slimfit/baseline.json")
    let answer = found(doctor(dir))
    assert_eq(answer.map(f => f.0), ["slimfit"])
    assert_eq(
      answer[0].2,
      "take back its last known version: `git checkout -- .slimfit/baseline.json`",
    )
    let (code, next) = strict_next(dir)
    assert_eq((code, kinds(next)), (0, ["drift-slimfit"]))
    guard next.get("tasks") is Some(Array([Object(task)])) &&
      task.get("accept") is Some(String(accept)) else {
      fail(Json::object(next).stringify())
    }
    assert_true(
      accept.contains(
        "its `unchecked` names no `slimfit` (none begins `slimfit: `)",
      ),
      msg=accept,
    )
    let baseline_files = [".slimfit/baseline.json"]
    assert_true(!accepted(doctor(dir), "slimfit", baseline_files))
    // Still lost, slimfit not to be found: no finding, but slimfit
    // unchecked, so the task is not accepted; next exits 0, strict 2.
    let bare = { "PATH": "/usr/bin:/bin" }
    let unread = doctor(dir, env=bare)
    assert_eq(rules(unread), [])
    assert_true(!accepted(unread, "slimfit", baseline_files))
    let (code, out, _) = tide_cli(["next", "--all", "--dir", dir], env=bare)
    assert_eq((code, kinds(object(out))), (0, []), msg=out)
    let (code, out, _) = tide_cli(
      ["next", "--strict", "--all", "--dir", dir],
      env=bare,
    )
    assert_eq(code, @drift.UNCHECKED, msg=out)
    // upgrade, previewed and run twice, names it missing and writes neither
    // it nor anything else.
    for args in [["--dry-run"], [], []] {
      let (code, out, _) = tide_cli(["upgrade", "--dir", dir, ..args])
      assert_eq(code, 0, msg=out)
      let upgraded = object(out)
      assert_eq(upgraded.get("written"), Some(Json::array([])), msg=out)
      guard upgraded.get("missing") is Some(Array([Object(missing)])) else {
        fail(out)
      }
      assert_eq(missing.get("rule"), Some(Json::string("slimfit")))
      assert_true(!@fs.exists("\{dir}/.slimfit/baseline.json"))
    }
    // Taken back by its fix: as it was, and the task gone.
    ignore(git(dir, ["checkout", "--", ".slimfit/baseline.json"]))
    assert_eq(@fs.read_text("\{dir}/.slimfit/baseline.json"), baseline)
    assert_eq(rules(doctor(dir)), [])
    assert_true(accepted(doctor(dir), "slimfit", baseline_files))
    // Another rule unchecked (a gate step behind a wrapper): slimfit's task
    // still accepted, though strict refuses the scan.
    let gate = @fs.read_text("\{dir}/gate.sh")
    own(dir, "gate.sh", gate => {
      gate.replace(old="\nslimfit check\n", new="\nretry slimfit check\n")
    })
    let other = doctor(dir)
    assert_eq(rules(other), [])
    assert_true(
      other.get("unchecked") is Some(Array([String(why)])) &&
      why.has_prefix("gate_step: "),
      msg=Json::object(other).stringify(),
    )
    assert_true(accepted(other, "slimfit", baseline_files))
    let (code, _) = strict_next(dir)
    assert_eq(code, @drift.UNCHECKED)
    @fs.write_text("\{dir}/gate.sh", gate, create_mode=CreateOrTruncate)
    // slimfit.toml deleted and the deletion committed: taken back from
    // before that commit.
    ignore(git(dir, ["rm", "--quiet", "slimfit.toml"]))
    ignore(
      git(dir, [
        "-c", "user.name=t", "-c", "user.email=t@t", "commit", "--quiet", "-m", "lose it",
      ]),
    )
    let lost = git(dir, ["rev-parse", "HEAD"])
    let answer = found(doctor(dir))
    assert_eq(answer.map(f => f.0), ["slimfit"])
    assert_eq(
      answer[0].2,
      "take back its last known version: `git checkout \{lost}^ -- slimfit.toml`",
    )
    ignore(git(dir, ["checkout", "\{lost}^", "--", "slimfit.toml"]))
    assert_eq(rules(doctor(dir)), [])
  })
}

///|
async test "a new tool whose slimfit init failed is named so, and so is its scan after" {
  if !fits_here() {
    println("not run: no slimfit on this host")
    return
  }
  @scratch.with_dir("new", async fn(root) {
    // slimfit whose init exits 127; its doctor is slimfit's own.
    let stubs = "\{root}/stubs"
    @fs.mkdir(stubs)
    let real = @process.run(
        "/bin/sh",
        ["-c", "command -v slimfit"],
        stdout=Collect,
      )
      .stdout_text()
      .trim()
    @fs.write_text(
      "\{stubs}/slimfit",
      "#!/bin/sh\n[ \"$1\" = init ] && exit 127\nexec \{real} \"$@\"\n",
      permission=0o755,
    )
    let path = @env.get_env_var("PATH").unwrap_or("")
    let env = { "PATH": "\{stubs}:\{path}" }
    let dir = "\{root}/plans"
    let (code, out, _) = tide_cli(["new", "plans", "--dir", dir], env~)
    assert_eq(code, 0, msg=out)
    assert_true(out.contains("`slimfit init` exited 127"), msg=out)
    let answer = found(doctor(dir, env~))
    assert_eq(answer.map(f => f.0), ["slimfit"])
    assert_eq(
      answer[0].1,
      "slimfit: no .slimfit/baseline.json: `slimfit check` holds nothing",
    )
    assert_true(
      answer[0].2.has_prefix(
        "no version of it was ever recorded, so measure it: `slimfit init`",
      ),
      msg=answer[0].2,
    )
    // slimfit not found at all: unchecked, so strict refuses, and no task.
    let (code, out, _) = tide_cli(["next", "--strict", "--all", "--dir", dir], env={
      "PATH": "/usr/bin:/bin",
    })
    assert_eq(code, @drift.UNCHECKED, msg=out)
    guard object(out).get("unchecked") is Some(Array([String(why)])) else {
      fail(out)
    }
    assert_true(why.has_prefix("slimfit: "), msg=why)
  })
}
