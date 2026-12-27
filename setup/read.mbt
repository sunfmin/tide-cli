///|
/// Directories `doctor` never reads: git's, moon's builds and downloads.
let unread : Array[String] = [
  ".git", "_build", ".mooncakes", "target", "node_modules",
]

///|
/// What `doctor`, `upgrade` and `add` read of a file: a moon module's,
/// package's and source's, a native stub's C, a script, the sourced
/// `moon-path`, a workflow (the release's is the skeleton's), a document,
/// the pins at the root, `slimfit.toml`, `truefit.toml` (for its
/// `[promises] tests`) and the record `tide-cli new` wrote.
fn readable(name : String) -> Bool {
  name == "moon.mod" ||
  name == @skeleton.record_path ||
  name == "moon.pkg" ||
  name == ".moon-version" ||
  name == ".agent-cli-rev" ||
  name == "truefit.toml" ||
  name == "slimfit.toml" ||
  name == ".gitignore" ||
  name == "moon-path" ||
  name.has_suffix(".mbt") ||
  name.has_suffix(".c") ||
  name.has_suffix(".sh") ||
  name.has_suffix(".yml") ||
  name.has_suffix(".md")
}

///|
/// The files of the tool at `dir` that `doctor` and `upgrade` read, by their paths
/// relative to `dir`. It writes nothing.
pub async fn read(dir : String) -> Map[String, String] {
  let files : Map[String, String] = Map([])
  async fn walk(rel : String) -> Unit {
    let at = if rel == "" { dir } else { "\{dir}/\{rel}" }
    for name in @fs.readdir(at, include_hidden=true, sort=true) {
      let path = if rel == "" { name } else { "\{rel}/\{name}" }
      // The plan needs only their presence. Even an empty file or a
      // symlink belongs to the tool, so don't read or follow it.
      if path == @skeleton.sendoff_path || path == "factorium.toml" {
        files[path] = ""
        continue
      }
      match @fs.kind("\{dir}/\{path}") {
        Directory => if !unread.contains(name) { walk(path) }
        Regular =>
          if readable(name) {
            files[path] = @fs.read_text("\{dir}/\{path}")
          }
        _ => ()
      }
    }
  }
  walk("")
  files
}

///|
/// The scan of the tool at `dir`, which `doctor` and `next` both answer:
/// its files as `read` reads them; agent-cli's newest commit, read from
/// `agent_cli` (a repository git reaches; by default `TIDE_CLI_AGENT_CLI`
/// when set, else agent-cli's public repository) for tide-cli's own
/// repository alone, a tool's never; and slimfit's setup as `slimfit
/// doctor` judges it. What could not be read is in its `unchecked`. It
/// writes nothing.
pub async fn scan(dir : String, agent_cli? : String) -> @drift.Scan {
  let files = read(dir)
  let newest = if @drift.is_tide_cli(files) {
    Some(newest_agent_cli(agent_cli.unwrap_or(agent_cli_repository())))
  } else {
    None
  }
  @drift.scan(files, newest_agent_cli=newest, slimfit=slimfit(dir))
}

///|
/// Where agent-cli's repository is read from: `TIDE_CLI_AGENT_CLI` when set
/// (a test's stand-in), else its public repository.
fn agent_cli_repository() -> String {
  match @env.get_env_var("TIDE_CLI_AGENT_CLI") {
    Some(url) if url != "" => url
    _ => "https://github.com/sunfmin/agent-cli"
  }
}

///|
/// The newest commit, `HEAD`, of the repository at `url`, as `git
/// ls-remote` reads it; or why it could not be read.
async fn newest_agent_cli(url : String) -> Result[String, String] {
  let ran = @process.run(
    "git",
    ["ls-remote", url, "HEAD"],
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  ) catch {
    error =>
      return Err("`git ls-remote \{url} HEAD` could not be run: \{error}")
  }
  let out = ran.stdout_text().trim().to_owned()
  match out.find("\t") {
    Some(i) if ran.exit_code == 0 => Ok(out[:i].to_owned())
    _ =>
      Err(
        "`git ls-remote \{url} HEAD` answered no commit (exit \{ran.exit_code}): \{ran.stderr_text().trim()}",
      )
  }
}

///|
/// What `program args` answers run in `dir`: its exit code and stdout, or
/// why it could not be run.
async fn ran(
  program : String,
  args : Array[String],
  dir : String,
) -> Result[(Int32, String, String), String] {
  let ran = @process.run(
    program,
    args,
    cwd=dir,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  ) catch {
    error =>
      return Err("`\{program} \{args.join(" ")}` could not be run: \{error}")
  }
  Ok((ran.exit_code, ran.stdout_text(), ran.stderr_text()))
}

///|
/// The command that takes back the last version git knows of `path` in the
/// repository at `dir`: from the index, where the file is gone and the
/// index still holds it; from `HEAD`, where it holds it otherwise than the
/// file; else from before the commit that deleted it. `None` where git
/// never held it, or holds only what is there.
async fn known(dir : String, path : String) -> String? {
  let there = @fs.exists("\{dir}/\{path}")
  let ok = async fn(args : Array[String]) -> Bool {
    ran("git", args, dir) is Ok((0, _, _))
  }
  if !there && ok(["ls-files", "--error-unmatch", "--", path]) {
    return Some("git checkout -- \{path}")
  }
  if ok(["cat-file", "-e", "HEAD:\{path}"]) {
    if !there || !ok(["diff", "--quiet", "HEAD", "--", path]) {
      return Some("git checkout HEAD -- \{path}")
    }
    return None
  }
  match ran("git", ["rev-list", "-1", "HEAD", "--", path], dir) {
    Ok((0, out, _)) if out.trim() != "" =>
      Some("git checkout \{out.trim()}^ -- \{path}")
    _ => None
  }
}

///|
/// slimfit's setup in the tool's repository at `dir`: `slimfit doctor`'s
/// findings, the judgement this reuses, the last known version git holds of
/// `slimfit.toml` and of the baseline, and whether the baseline is there;
/// or why `slimfit doctor` could not answer. It writes nothing.
async fn slimfit(dir : String) -> Result[@drift.Slimfit, String] {
  let line = "slimfit doctor --repo \{dir}"
  let (code, out, err) = match ran("slimfit", ["doctor", "--repo", dir], dir) {
    Ok(answer) => answer
    Err(why) => return Err(why)
  }
  let said = if err.trim() != "" { err.trim() } else { out.trim() }
  guard code == 0 else { return Err("`\{line}` exited \{code}: \{said}") }
  let parsed : Json? = Some(@json.parse(out)) catch { _ => None }
  guard parsed is Some(Object(answer)) else {
    return Err("`\{line}` answered no JSON object: \{said}")
  }
  guard answer.get("findings") is Some(Array(findings)) else {
    return Err("`\{line}` answered no `findings`: \{said}")
  }
  let findings = findings.filter_map(f => {
    guard f is Object(f) &&
      f.get("kind") is Some(String(kind)) &&
      f.get("what") is Some(String(what)) &&
      f.get("fix") is Some(String(fix)) else {
      return None
    }
    Some((kind, what, fix))
  })
  let restore : Map[String, String] = Map([])
  for path in [@drift.slimfit_config, @drift.slimfit_baseline] {
    if known(dir, path) is Some(command) {
      restore[path] = command
    }
  }
  Ok({
    findings,
    restore,
    baseline: @fs.exists("\{dir}/\{@drift.slimfit_baseline}"),
  })
}
