///|
/// What `tide-cli new` answers: the files it wrote and what the new tool
/// still lacks; what `upgrade` and `add` answer: the files they wrote and
/// left, each with why, its path under the tool's directory; or the faults
/// a command refused for.
pub enum Answer {
  New(written~ : Array[String], findings~ : Array[(String, String)])
  Upgraded(@skeleton.Plan)
  Refused(Array[@skeleton.Fault])
}

///|
pub impl ToJson for Answer with fn to_json(self) {
  match self {
    New(written~, findings~) =>
      {
        "written": Json::array(written.map(Json::string)),
        "findings": Json::array(
          findings.map(f => {
            "finding": Json::string(f.0),
            "fix": Json::string(f.1),
          }),
        ),
      }
    Upgraded(plan) =>
      {
        "written": Json::array(
          plan.written.map(w => {
            "path": Json::string(w.path),
            "why": Json::string(w.why),
          }),
        ),
        "left": Json::array(
          plan.left.map(l => {
            "path": Json::string(l.path),
            "why": Json::string(l.why),
            "fix": Json::string(l.fix),
            "integrate": Json::boolean(l.integrate),
          }),
        ),
      }
    Refused(faults) => {
      let error = if faults.length() == 1 {
        faults[0].message
      } else {
        "the command was refused: see each fault"
      }
      {
        "error": Json::string(error),
        "faults": Json::array(faults.map(ToJson::to_json)),
      }
    }
  }
}

///|
/// What `dir` holds now: why `new` may not write there, if it may not.
async fn target(dir : String) -> @skeleton.Refusal? {
  if !@fs.exists(dir) {
    return None
  }
  match @fs.kind(dir) {
    Directory =>
      if @fs.readdir(dir, include_hidden=true).is_empty() {
        None
      } else {
        Some(NotEmpty)
      }
    _ => Some(NotADirectory)
  }
}

///|
/// Writes the tool `name` into `dir`, a directory missing or empty, then
/// runs `git init`, `slimfit init`, `docfit init` and `truefit promise` there and stages
/// every file; with `dry_run`, writes and runs nothing. It refuses, naming
/// every fault at once and writing nothing, for a bad name or a target it
/// may not write into.
pub async fn new(name : String, dir~ : String, dry_run~ : Bool) -> Answer {
  let faults = []
  if !@skeleton.good_name(name) {
    faults.push(@skeleton.Fault::new(BadName, name~, dir~))
  }
  if target(dir) is Some(refusal) {
    faults.push(@skeleton.Fault::new(refusal, name~, dir~))
  }
  if !faults.is_empty() {
    return Refused(faults)
  }
  let files = @skeleton.files(name)
  let written = files.map(file => "\{dir}/\{file.0}")
  let findings = @skeleton.findings(name)
  findings.push_iter(moon_findings().iter())
  if dry_run {
    return New(written~, findings~)
  }
  for file in files {
    let path = "\{dir}/\{file.0}"
    if parent(path) is Some(parent) {
      @fs.mkdir(parent, recursive=true, allow_existing=true)
    }
    @fs.write_text(
      path,
      file.1,
      create_mode=CreateOrTruncate,
      permission=if file.2 { 0o755 } else { 0o644 },
    )
  }
  for
    step in [
      ["git", "init", "--quiet", "--initial-branch=main"],
      ["git", "add", "--all"],
      ["slimfit", "init"],
      ["docfit", "init"],
      ["truefit", "promise"],
      ["git", "add", "--all"],
    ] {
    if run(step, dir) is Some(finding) {
      findings.push(finding)
    }
  }
  New(written~, findings~)
}

///|
/// The directory that holds `path`, if it names one.
fn parent(path : String) -> String? {
  match path.rev_find("/") {
    Some(0) | None => None
    Some(i) => Some(path[:i].to_owned())
  }
}

///|
/// Runs `step` in `dir`: a finding naming what to run by hand when it
/// failed, or when this machine lacks its program.
async fn run(step : Array[String], dir : String) -> (String, String)? {
  let line = step.join(" ")
  let fix = "run `\{line}` in \{dir}"
  let ran = @process.run(
    step[0],
    step[1:],
    cwd=dir,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  ) catch {
    error =>
      return Some(
        (
          "`\{step[0]}` could not be run: \{error}",
          "install it (`brew install sunfmin/tap/\{step[0]}` for a fit), then \{fix}",
        ),
      )
  }
  if ran.exit_code == 0 {
    None
  } else {
    let said = ran.stderr_text().trim().to_owned()
    Some(("`\{line}` exited \{ran.exit_code}: \{said}", fix))
  }
}

///|
/// What the new tool's gate needs of moon that this machine lacks: the
/// toolchain at `$HOME/.moon/bin` that `.moon-version` pins, `moon version`
/// saying it, and `moonc -v` the compiler `MOONC` in `packaging/release.sh`
/// names, which `release.sh dry` holds it to.
async fn moon_findings() -> Array[(String, String)] {
  let want = @skeleton.moon_version()
  let moonc = @skeleton.moonc()
  let home = @env.get_env_var("HOME").unwrap_or("~")
  let bin = "\{home}/.moon/bin"
  let fix = "install the toolchain `.moon-version` pins at $HOME/.moon/bin: `packaging/release.sh moon` where none is there, or MoonBit's installer given `\{moonc}` (`tide-cli help release`)"
  let said = async fn(program : String, arg : String) -> String? {
    let ran = @process.run(
      "\{bin}/\{program}",
      [arg],
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    ) catch {
      _ => return None
    }
    Some(ran.stdout_text().trim().to_owned())
  }
  guard said("moon", "version") is Some(have) else {
    return [
      ("this machine has no moon at \{bin}/moon, which the gate runs", fix),
    ]
  }
  if have != want {
    return [("the gate runs moon `\{want}`, and \{bin}/moon is `\{have}`", fix)]
  }
  let compiler = said("moonc", "-v").unwrap_or("").split(" ").next()
  if compiler is Some(compiler) && compiler == "v\{moonc}" {
    []
  } else {
    [
      (
        "packaging/release.sh builds with moonc `\{moonc}`, and \{bin}/moonc is `\{compiler.unwrap_or("")}`",
        fix,
      ),
    ]
  }
}

///|
/// Brings the tool at `dir` to this tide-cli's skeleton (`@skeleton.upgrade`):
/// each file written beside itself, then moved over it, the record last, so
/// a kill midway leaves a tool the next run finishes. With `dry_run`, writes
/// nothing and answers the same.
pub async fn upgrade(dir : String, dry_run~ : Bool) -> Answer {
  apply(@skeleton.upgrade(tool(dir), dir~), dir~, dry_run~)
}

///|
/// What `upgrade` does to the tool at `dir`, with `capability` added
/// (`@skeleton.add`); with `strict`, refused, writing nothing, where it
/// would leave a file that needs integrating by hand.
pub async fn add(
  capability : String,
  dir : String,
  dry_run~ : Bool,
  strict~ : Bool,
) -> Answer {
  apply(@skeleton.add(tool(dir), capability, dir~, strict~), dir~, dry_run~)
}

///|
/// The files of the tool at `dir` as `read` reads them; none where `dir` is
/// no directory, which `upgrade` then refuses as holding no record.
async fn tool(dir : String) -> Map[String, String] {
  if @fs.exists(dir) && @fs.kind(dir) is Directory {
    read(dir)
  } else {
    Map([])
  }
}

///|
/// Writes `planned` into the tool at `dir`, unless `dry_run`: its answer,
/// each path under `dir`.
async fn apply(
  planned : Result[@skeleton.Plan, Array[@skeleton.Fault]],
  dir~ : String,
  dry_run~ : Bool,
) -> Answer {
  let plan = match planned {
    Ok(plan) => plan
    Err(faults) => return Refused(faults)
  }
  if !dry_run {
    for file in plan.written {
      let path = "\{dir}/\{file.path}"
      if parent(path) is Some(parent) {
        @fs.mkdir(parent, recursive=true, allow_existing=true)
      }
      let beside = "\{path}.tide-cli-upgrade"
      @fs.write_text(
        beside,
        file.text,
        create_mode=CreateOrTruncate,
        permission=if path.has_suffix(".sh") { 0o755 } else { 0o644 },
      )
      @fs.rename(beside, path, replace=true)
    }
  }
  Upgraded({
    written: plan.written.map(w => { ..w, path: "\{dir}/\{w.path}", }),
    left: plan.left.map(l => { ..l, path: "\{dir}/\{l.path}", }),
  })
}
