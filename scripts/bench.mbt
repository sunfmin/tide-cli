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
/// The stand-in of every program a script runs but GitHub's `gh`: it appends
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
/// `gh`, answering as GitHub does of a tool `demo`'s release v1.2.3 and of
/// the tap's runs dispatched to build it, its `--jq` applied by jq; each call
/// appended to `$LOG` as a line. Its state is under `$GH`:
///
/// - `release`, there while the release is: `draft` or `published` (empty
///   when origin's hook made it, as the tool's release.yml does once the tag
///   is pushed); `assets/` its files. As GitHub does, an upload leaves a
///   draft a draft;
/// - `tag`, there while origin has the tag, which `--verify-tag` requires;
/// - `clock`, the time `date` reads, and `plan`, how each run goes, a line a
///   run:
///   - `ok`: its step runs, and it ends green 195s after its dispatch;
///   - `red`: its step fails, 60s after;
///   - `lost`: GitHub gives it no runner, and fails it 903s after;
///   - `stopped`: someone cancels it in the queue, 60s after;
///   - `nojobs`: its workflow does not start, so it has no job.
///
/// The first list after a dispatch and the first read of a run's jobs fail,
/// as GitHub's API at times does, the error's body on stdout, where `gh api`
/// prints it.
pub let gh : String =
  #|#!/bin/sh
  #|echo "gh $*" >>"$LOG"
  #|for a in "$@"; do jq=$a; done # --jq's filter comes last
  #|case " $* " in
  #|*" --verify-tag "*) [ -f "$GH/tag" ] || { echo "tag v1.2.3 doesn't exist in the repo" >&2; exit 1; } ;;
  #|esac
  #|flaky() { [ -f "$GH/$1" ] || { : >"$GH/$1"; echo '{"message": "Server Error"}'; echo "gh: HTTP 502" >&2; exit 1; }; }
  #|assets() { while [ "$1" != -- ]; do shift; done; shift; cp -- "$@" "$GH/assets/"; }
  #|now=$(cat "$GH/clock" 2>/dev/null)
  #|count=$(ls "$GH/runs" 2>/dev/null | wc -l | tr -d ' ')
  #|of() {
  #|    read -r kind at <"$GH/runs/$1"
  #|    runner=7 steps='{"name": "Build"}' why="Process completed with exit code 1."
  #|    case $kind in
  #|    ok) ends=195 conclusion=success ;;
  #|    red) ends=60 conclusion=failure ;;
  #|    lost) ends=903 conclusion=failure runner=0 steps= why="The job was not acquired by Runner" ;;
  #|    stopped) ends=60 conclusion=cancelled runner=0 steps= why="The run was canceled" ;;
  #|    nojobs) ends=0 conclusion=startup_failure ;;
  #|    esac
  #|    status=completed
  #|    [ $((now - at)) -ge "$ends" ] || status=queued conclusion=
  #|}
  #|case "$1 $2" in
  #|"release view") [ -f "$GH/release" ] || { echo "release not found" >&2; exit 1; } ;;
  #|"release delete") rm "$GH/release" ;;
  #|"release upload") [ -f "$GH/release" ] || exit 1; assets "$@" ;;
  #|"release create") [ ! -f "$GH/release" ] || exit 1; echo published >"$GH/release"; assets "$@" ;;
  #|"release edit")
  #|    [ -f "$GH/release" ] || exit 1
  #|    case " $* " in *" --draft=false "*) echo published >"$GH/release" ;; esac
  #|    ;;
  #|"run cancel") ;;
  #|"workflow run")
  #|    count=$((count + 1))
  #|    echo "$(sed -n "${count}p" "$GH/plan") $now" >"$GH/runs/$count"
  #|    ;;
  #|"run list")
  #|    [ "$count" = 0 ] || flaky "listed-$count"
  #|    for r in $(ls "$GH/runs"); do echo "{\"databaseId\": $r, \"displayTitle\": \"demo v1.2.3\"}"; done | jq -s . | jq -r "$jq"
  #|    ;;
  #|"run view")
  #|    of "$3"
  #|    case " $* " in
  #|    *" --log-failed "*) [ "$kind" != red ] || echo "the failed step's log" ;;
  #|    *) echo "{\"status\": \"$status\", \"conclusion\": \"$conclusion\"}" | jq -r "$jq" ;;
  #|    esac
  #|    ;;
  #|"api repos/sunfmin/homebrew-tap/actions/runs/"*)
  #|    r=${2%/jobs}
  #|    r=${r##*/}
  #|    flaky "read-$r"
  #|    of "$r"
  #|    job="{\"id\": 90$r, \"steps\": [$steps], \"runner_id\": $runner}"
  #|    [ "$kind" != nojobs ] || job=
  #|    echo "{\"jobs\": [$job]}" | jq -r "$jq"
  #|    ;;
  #|"api repos/sunfmin/homebrew-tap/check-runs/90"*)
  #|    r=${2%/annotations}
  #|    of "${r##*/90}"
  #|    echo "[{\"annotation_level\": \"failure\", \"message\": \"$why\"}]" | jq -r "$jq"
  #|    ;;
  #|*)
  #|    echo "the stand-in gh has no: $*" >&2
  #|    exit 1
  #|    ;;
  #|esac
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
