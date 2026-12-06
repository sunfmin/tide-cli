///|
/// What `tide-cli new` answers: the files it wrote and what the new tool
/// still lacks, or the faults it refused for.
pub enum Answer {
  New(written~ : Array[String], findings~ : Array[(String, String)])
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
/// What the new tool's gate needs of moon that this machine lacks: the moon
/// at `$HOME/.moon/bin`, at the version `.moon-version` pins.
async fn moon_findings() -> Array[(String, String)] {
  let want = @skeleton.moon_version()
  let home = @env.get_env_var("HOME").unwrap_or("~")
  let moon = "\{home}/.moon/bin/moon"
  let fix = "install moon `\{want}` at $HOME/.moon/bin (`moon upgrade`, or https://www.moonbitlang.com/download)"
  let have = @process.run(moon, ["version"], stdout=Collect, stderr=Collect, accepted_exit_code=_ => {
    true
  }) catch {
    _ =>
      return [("this machine has no moon at \{moon}, which the gate runs", fix)]
  }
  if have.stdout_text().trim() == want {
    []
  } else {
    [
      (
        "the gate runs moon `\{want}`, and \{moon} is `\{have.stdout_text().trim()}`",
        fix,
      ),
    ]
  }
}
