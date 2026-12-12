///|
/// A stand-in for each program a tool's gate and `[idle]` run, which
/// appends its name and arguments to `$LOG` as a line, answers `--version`
/// as `<name> 0.0.0` (truefit as 9.0.0, past the gate's oldest truefit) and
/// `next` as a JSON object; moon and moonc also answer
/// as the toolchain `TIDE_CLI_MOON` and `TIDE_CLI_MOONC` name, so
/// scripts/moon-path asks no channel.
let recorder : String =
  #|#!/bin/sh
  #|name=$(basename "$0")
  #|echo "$name $*" >>"$LOG"
  #|case "$name $1" in
  #|"moon version") echo "moon 0.1.0 (stand-in)" ;;
  #|"moonc -v") echo "v0.0.0 (stand-in)" ;;
  #|"truefit --version") echo "truefit 9.0.0" ;;
  #|*" --version") echo "$name 0.0.0" ;;
  #|*" next") echo '{"by":"'"$name"'","tasks":[]}' ;;
  #|esac
  #|exit 0

///|
/// Runs `script` under `/bin/sh -c` in the tool at `dir`, its programs the
/// recorders under `root`, on a PATH like factorium's daemon's, which has no
/// moon: what it printed, and each program it ran with its arguments, in
/// order. `None` on Windows, where neither a gate's stand-ins nor the daemon
/// run.
async fn recorded(
  root : String,
  dir : String,
  script : String,
) -> (String, Array[String])? {
  if @env.get_env_var("OS") is Some("Windows_NT") {
    println("not run: the stand-ins are shell scripts")
    return None
  }
  let bin = "\{root}/home/.moon/bin"
  let stubs = "\{root}/stubs"
  @fs.mkdir(bin, recursive=true, allow_existing=true)
  @fs.mkdir(stubs, recursive=true, allow_existing=true)
  for program in ["moon", "moonc"] {
    @fs.write_text("\{bin}/\{program}", recorder, permission=0o755)
  }
  for program in ["slimfit", "docfit", "truefit", "tide-cli"] {
    @fs.write_text("\{stubs}/\{program}", recorder, permission=0o755)
  }
  // The release's own steps are release.sh's tests': here it is a step.
  // Removed first: a file rewritten keeps its mode.
  @fs.remove("\{dir}/packaging/release.sh")
  @fs.write_text("\{dir}/packaging/release.sh", recorder, permission=0o755)
  let log = "\{root}/argv.log"
  @fs.write_text(log, "", create_mode=CreateOrTruncate)
  let ran = @process.run(
    "/bin/sh",
    ["-c", script],
    cwd=dir,
    inherit_env=false,
    extra_env={
      "HOME": "\{root}/home",
      "PATH": "\{stubs}:/usr/bin:/bin",
      "LOG": log,
      "TIDE_CLI_MOON_HOME": "\{root}/home/.moon",
      "TIDE_CLI_MOON": "moon 0.1.0 (stand-in)",
      "TIDE_CLI_MOONC": "v0.0.0 (stand-in)",
    },
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  assert_eq(ran.exit_code, 0, msg=ran.stderr_text())
  let lines = @fs.read_text(log)
    .split("\n")
    .filter(line => line != "")
    .map(line => line.to_owned())
    .collect()
  Some((ran.stdout_text(), lines))
}

///|
async test "a new tool's gate runs each step, slimfit check among them, as tide-cli doctor reads it" {
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  guard recorded(root, dir, "sh gate.sh") is Some((_, ran)) else { return }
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
  guard recorded(root, dir, "sh gate.sh") is Some((_, ran)) else { return }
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
  guard recorded(root, dir, "sh gate.sh") is Some((_, ran)) else { return }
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
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let dir = fresh(root)
  guard recorded(root, dir, idle_tasks(dir)) is Some((said, ran)) else {
    return
  }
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
  guard recorded(root, dir, idle_tasks(dir)) is Some((_, ran)) else { return }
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
  guard recorded(root, dir, idle_tasks(dir)) is Some((_, ran)) else { return }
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
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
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
}

///|
async test "a new tool whose slimfit init failed is named so, and so is its scan after" {
  if !fits_here() {
    println("not run: no slimfit on this host")
    return
  }
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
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
}
