///|
/// What `tide-cli new` answers: the files it wrote and what the new tool
/// still lacks; what `upgrade` and `add` answer: the files they wrote and
/// left, each with why, its path under the tool's directory, and what they
/// never write still missing (`@drift.missing`: slimfit's setup); or the
/// faults a command refused for.
pub enum Answer {
  New(written~ : Array[String], findings~ : Array[(String, String)])
  Upgraded(@skeleton.Plan, missing~ : Json)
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
    Upgraded(plan, missing~) => {
      let answer : Map[String, Json] = {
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
      if plan.callers is Some(callers) {
        answer["callers"] = Json::string(callers)
      }
      if missing is Object(more) {
        for key, value in more {
          answer[key] = value
        }
      }
      Json::object(answer)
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
/// runs `git init`, `scripts/moon-path` (finding, or installing, the
/// toolchain its gate builds with), `slimfit init`, `docfit init` and
/// `truefit check` there and stages
/// every file; with `dry_run`, writes and runs nothing. It refuses, naming
/// every fault at once and writing nothing, for a bad name or a target it
/// may not write into.
pub async fn new(
  name : String,
  dir~ : String,
  dry_run~ : Bool,
  description~ : String = "",
) -> Answer {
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
  // A plan from nothing: every file of the skeleton's, written as
  // `upgrade` writes its own.
  let plan : @skeleton.Plan = {
    written: @skeleton.files(name, description~).map(file => {
      path: file.0,
      text: file.1,
      why: "missing: `new` writes it",
    }),
    left: [],
    callers: None,
  }
  let written = write(plan, dir~, dry_run~).written.map(w => w.path)
  let findings = @skeleton.findings(name, description~)
  if dry_run {
    return New(written~, findings~)
  }
  for
    step in [
      ["git", "init", "--quiet", "--initial-branch=main"],
      ["git", "add", "--all"],
      ["sh", "-c", ". scripts/moon-path"],
      ["slimfit", "init"],
      ["docfit", "init"],
      ["truefit", "check"],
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
  let plan = write(plan, dir~, dry_run~)
  // Read after writing: what is missing of what it never writes.
  Upgraded(plan, missing=@drift.missing(read(dir), slimfit(dir)))
}

///|
/// Writes each file of `plan` into `dir`, unless `dry_run`: beside itself,
/// then moved over it, in order, so a kill midway leaves a tool the next
/// run finishes; executable as `@skeleton.executable` says. Answers `plan`,
/// each path under `dir`.
async fn write(
  plan : @skeleton.Plan,
  dir~ : String,
  dry_run~ : Bool,
) -> @skeleton.Plan {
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
        permission=if @skeleton.executable(file.path) { 0o755 } else { 0o644 },
      )
      @fs.rename(beside, path, replace=file.path != @skeleton.sendoff_path)
    }
  }
  {
    written: plan.written.map(w => { ..w, path: "\{dir}/\{w.path}", }),
    left: plan.left.map(l => { ..l, path: "\{dir}/\{l.path}", }),
    callers: plan.callers,
  }
}
