///|
/// Directories `doctor` never reads: git's, moon's builds and downloads.
let unread : Array[String] = [
  ".git", "_build", ".mooncakes", "target", "node_modules",
]

///|
/// What `doctor`, `upgrade` and `add` read of a file: a moon module's,
/// package's and source's, a native stub's C, a script, the sourced
/// `moon-path`, a workflow (the release's is the skeleton's), a document,
/// the pins at the root, `factorium.toml` (for its `[cut]` and `[idle]`),
/// `truefit.toml` (for its `[promises] tests`) and the record `tide-cli new`
/// wrote.
fn readable(name : String) -> Bool {
  name == "moon.mod" ||
  name == @skeleton.record_path ||
  name == "moon.pkg" ||
  name == ".moon-version" ||
  name == ".agent-cli-rev" ||
  name == "factorium.toml" ||
  name == "truefit.toml" ||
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
/// Where agent-cli's repository is read from: `TIDE_CLI_AGENT_CLI` when set
/// (a test's stand-in), else its public repository.
fn agent_cli_repository() -> String {
  match @env.get_env_var("TIDE_CLI_AGENT_CLI") {
    Some(url) if url != "" => url
    _ => "https://github.com/sunfmin/agent-cli"
  }
}

///|
/// agent-cli's newest commit, its `HEAD`, as `git ls-remote` reads it; or
/// why it could not be read.
pub async fn newest_agent_cli() -> Result[String, String] {
  let url = agent_cli_repository()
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
