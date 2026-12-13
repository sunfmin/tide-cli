///|
/// A directory of its own for one test, which the test removes with
/// `remove_scratch`.
pub async fn scratch() -> String {
  @fs.tmpdir(prefix="tide-cli-new-")
}

///|
/// Removes `root`, a `scratch` directory, and the git repositories it may
/// hold. git writes its objects read-only, and Windows deletes a read-only
/// file only once it is made writable, which `@fs.remove` does not do and
/// Git Bash's `rm -rf` does. Every test removes its root through this, so
/// none can miss it when what it runs starts making a repository.
pub async fn remove_scratch(root : String) -> Unit {
  let ran = @process.run("rm", ["-rf", root], stderr=Collect, accepted_exit_code=_ => {
    true
  })
  guard ran.exit_code == 0 else {
    fail("`rm -rf \{root}` exited \{ran.exit_code}: \{ran.stderr_text()}")
  }
}

///|
/// Runs git in `dir`, kept from the user's config and any enclosing repo.
pub async fn git(dir : String, args : Array[String]) -> String {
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
/// What the stand-in `moon version` and `moonc -v` print: the toolchain a
/// bench holds as the gate holds its own, so scripts/moon-path asks no
/// channel.
pub let held_moon : (String, String) = (
  "moon 0.1.0 (stand-in)", "v0.0.0 (stand-in)",
)

///|
/// The stand-in of every program a script runs but GitHub's `gh` (the
/// release's tests hold theirs): it appends
/// its name and arguments to `$LOG` as a line and exits 0. It answers
/// `moon version` and `moonc -v` as `held_moon`; `moon build` makes
/// `$HOME/main.exe`, a binary that says the `$RELEASE_VERSION` it was built
/// at; `--version` as `<name> 0.0.0` (truefit as 9.0.0, past the gate's
/// oldest truefit) and `next` as a JSON object.
pub let recorder : String =
  #|#!/bin/sh
  #|name=$(basename "$0")
  #|echo "$name $*" >>"$LOG"
  #|case "$name $1" in
  #|"moon version") echo "moon 0.1.0 (stand-in)" ;;
  #|"moonc -v") echo "v0.0.0 (stand-in)" ;;
  #|"moon build")
  #|    printf '#!/bin/sh\necho "demo %s"\n' "$RELEASE_VERSION" >"$HOME/main.exe"
  #|    chmod +x "$HOME/main.exe"
  #|    echo "built native $HOME/main.exe"
  #|    ;;
  #|"truefit --version") echo "truefit 9.0.0" ;;
  #|*" --version") echo "$name 0.0.0" ;;
  #|*" next") echo '{"by":"'"$name"'","tasks":[]}' ;;
  #|esac
  #|exit 0
  #|

///|
/// A scratch directory, `root`, where a script runs on stand-ins alone:
/// `$HOME` is `root`/home, `$LOG` `root`/log, and `PATH` is `root`/bin's
/// programs before the system's, like factorium's daemon's, which has no
/// moon. Unix only: the stand-ins are shell scripts.
pub struct Bench {
  root : String
  priv mut held : Bool
}

///|
/// A new bench, holding no program yet; `None` on Windows.
pub async fn Bench::new() -> Bench? {
  if @env.get_env_var("OS") is Some("Windows_NT") {
    println("not run: the stand-ins are shell scripts")
    return None
  }
  let root = scratch()
  for dir in ["\{root}/bin", "\{root}/home"] {
    @fs.mkdir(dir, recursive=true)
  }
  @fs.write_text("\{root}/log", "")
  Some({ root, held: false, })
}

///|
/// Puts `script` on PATH as the program `name`.
pub async fn Bench::program(
  self : Bench,
  name : String,
  script : String,
) -> Unit {
  let path = "\{self.root}/bin/\{name}"
  // Removed first: a file rewritten keeps its mode.
  @fs.remove(path) catch {
    _ => ()
  }
  @fs.write_text(path, script, permission=0o755)
}

///|
/// Holds the stand-in toolchain, `recorder` as moon and moonc, as the gate
/// holds its own (`held_moon`), with `beside` in its bin: those are found
/// only on the PATH scripts/moon-path leaves.
pub async fn Bench::hold_moon(
  self : Bench,
  beside~ : Array[(String, String)] = [],
) -> Unit {
  let bin = "\{self.root}/home/.moon/bin"
  @fs.mkdir(bin, recursive=true, allow_existing=true)
  for program in [("moon", recorder), ("moonc", recorder), ..beside] {
    @fs.write_text("\{bin}/\{program.0}", program.1, permission=0o755)
  }
  self.held = true
}

///|
/// What a script run on a bench did: its exit code, stdout and stderr.
pub struct Ran {
  code : Int32
  out : String
  err : String
}

///|
/// Runs `script` under `/bin/sh -c` in `cwd`, on the bench's environment
/// and nothing else, `env` added over it.
pub async fn Bench::run(
  self : Bench,
  script : String,
  cwd~ : String,
  env~ : Map[String, String] = {},
) -> Ran {
  let all = {
    "HOME": "\{self.root}/home",
    // sha256sum is in /sbin on macOS.
    "PATH": "\{self.root}/bin:/usr/bin:/bin:/usr/sbin:/sbin",
    "LOG": "\{self.root}/log",
  }
  if self.held {
    all["TIDE_CLI_MOON_HOME"] = "\{self.root}/home/.moon"
    all["TIDE_CLI_MOON"] = held_moon.0
    all["TIDE_CLI_MOONC"] = held_moon.1
  }
  for key, value in env {
    all[key] = value
  }
  let ran = @process.run(
    "/bin/sh",
    ["-c", script],
    cwd~,
    inherit_env=false,
    extra_env=all,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  { code: ran.exit_code, out: ran.stdout_text(), err: ran.stderr_text(), }
}

///|
/// Each line the stand-ins appended to `$LOG` since it was last cleared, in
/// order: a program run and its arguments.
pub async fn Bench::log(self : Bench) -> Array[String] {
  @fs.read_text("\{self.root}/log")
  .split("\n")
  .filter(line => line != "")
  .map(line => line.to_owned())
  .collect()
}

///|
/// Empties `$LOG`.
pub async fn Bench::clear_log(self : Bench) -> Unit {
  @fs.write_text("\{self.root}/log", "", create_mode=CreateOrTruncate)
}

///|
/// Removes the bench and all it holds.
pub async fn Bench::remove(self : Bench) -> Unit {
  remove_scratch(self.root)
}
