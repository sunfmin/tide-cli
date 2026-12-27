///|
/// `gh`, answering as GitHub does of a tool `demo`'s release v1.2.3 and of
/// the tap's runs dispatched to build it, its `--jq` applied by jq; each call
/// appended to `$LOG` as a line. Its state is under `$GH`:
///
/// - `release`, there while the release is: `draft` or `published` (the
///   time of the push when origin's hook made it, as the tool's release.yml
///   does once the tag is pushed); `assets/` its files. As GitHub does, an
///   upload leaves a draft a draft;
/// - `own`, how the run of the tool's own release.yml that push starts ends,
///   60s after it: `success` or `failure`. An earlier cut's red run on the
///   same tag is listed beside it;
/// - `tag`, there while origin has the tag, which `--verify-tag` requires;
/// - `clock`, the time `date` reads, and `plan`, how each run goes, a line a
///   run:
///   - `ok`: its step runs, and it ends green 195s after its dispatch;
///   - `red`: its step fails, 60s after;
///   - `lost`: GitHub gives it no runner, and fails it 903s after;
///   - `partly`: as `lost`, but only its macOS job: beside it one job ran,
///     green, and one was skipped, as in the runs of a tool the tap tests
///     elsewhere first;
///   - `mixed`: as `partly`, but the job that ran failed;
///   - `busy`: as `partly`, but the job that ran goes on until the end;
///   - `skipped`: it fails with no job but a skipped one;
///   - `stopped`: someone cancels it in the queue, 60s after;
///   - `nojobs`: its workflow does not start, so it has no job.
///
/// The first list after a dispatch and the first read of a run's jobs fail,
/// as GitHub's API at times does, the error's body on stdout, where `gh api`
/// prints it.
let gh : String =
  #|#!/bin/sh
  #|echo "gh $*" >>"$LOG"
  #|for a in "$@"; do jq=$a; done # --jq's filter comes last
  #|case " $* " in
  #|*" --verify-tag "*) [ -f "$GH/tag" ] || { echo "tag v1.2.3 doesn't exist in the repo" >&2; exit 1; } ;;
  #|esac
  #|flaky() { [ -f "$GH/$1" ] || { : >"$GH/$1"; echo '{"message": "Server Error"}'; echo "gh: HTTP 502" >&2; exit 1; }; }
  #|assets() { while [ "$1" != -- ]; do shift; done; shift; cp -- "$@" "$GH/assets/"; }
  #|now=$(cat "$GH/clock" 2>/dev/null)
  #|# Send TERM to release.sh as gh answers $TERM_ON.
  #|term() { [ "${TERM_ON:-}" != "$1" ] || kill -TERM "$(cat "$GH/pid")"; }
  #|skipped='{"id": 70, "conclusion": "skipped", "steps": [], "runner_id": null}'
  #|count=$(ls "$GH/runs" 2>/dev/null | wc -l | tr -d ' ')
  #|of() {
  #|    read -r kind at <"$GH/runs/$1"
  #|    runner=7 steps='{"name": "Build"}' beside= why="Process completed with exit code 1."
  #|    case $kind in
  #|    ok) ends=195 conclusion=success ;;
  #|    red) ends=60 conclusion=failure ;;
  #|    lost) ends=903 conclusion=failure runner=0 steps= why="The job was not acquired by Runner" ;;
  #|    partly | mixed | busy)
  #|        ends=903 conclusion=failure runner=0 steps= why="The job was not acquired by Runner"
  #|        ran='"success"'
  #|        [ "$kind" != mixed ] || ran='"failure"'
  #|        [ "$kind" != busy ] || [ $((now - at)) -ge "$ends" ] || ran=null
  #|        beside="{\"id\": 80$1, \"conclusion\": $ran, \"steps\": [{\"name\": \"Test\"}], \"runner_id\": 7}, $skipped, "
  #|        ;;
  #|    skipped) ends=60 conclusion=failure ;;
  #|    stopped) ends=60 conclusion=cancelled runner=0 steps= why="The run was canceled" ;;
  #|    nojobs) ends=0 conclusion=startup_failure ;;
  #|    esac
  #|    status=completed
  #|    [ $((now - at)) -ge "$ends" ] || status=queued conclusion=
  #|}
  #|url=https://github.com/sunfmin/demo/actions/runs
  #|own() {
  #|    old="{\"databaseId\": 500, \"displayTitle\": \"release v1.2.3\", \"status\": \"completed\", \"conclusion\": \"failure\", \"url\": \"$url/500\"}"
  #|    if [ "$2" = view ]; then
  #|        echo '{"jobs": [{"name": "linux-arm64", "conclusion": "failure", "steps": [{"name": "Build", "conclusion": "success"}, {"name": "Verify", "conclusion": "failure"}]}, {"name": "publish", "conclusion": "skipped", "steps": []}]}' | jq -r "$jq"
  #|    elif [ -f "$GH/release" ]; then
  #|        flaky own-listed
  #|        status=completed conclusion=$(cat "$GH/own")
  #|        [ $((now - $(cat "$GH/release"))) -ge 60 ] || status=in_progress conclusion=
  #|        echo "[{\"databaseId\": 501, \"displayTitle\": \"release v1.2.3\", \"status\": \"$status\", \"conclusion\": \"$conclusion\", \"url\": \"$url/501\"}, $old]" | jq -r "$jq"
  #|    else
  #|        echo "[$old]" | jq -r "$jq"
  #|    fi
  #|}
  #|case " $* " in
  #|" run "*" -R sunfmin/demo "*) own "$@"; exit ;;
  #|esac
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
  #|    term "$kind $status"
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
  #|    # A job given no runner ends cancelled, though its run ends in failure.
  #|    [ "$runner" != 0 ] || [ "$status" != completed ] || conclusion=cancelled
  #|    # GitHub says null of one that goes on.
  #|    if [ "$status" = completed ]; then conclusion="\"$conclusion\""; else conclusion=null; fi
  #|    job="{\"id\": 90$r, \"conclusion\": $conclusion, \"steps\": [$steps], \"runner_id\": $runner}"
  #|    case $kind in
  #|    nojobs) job= ;;
  #|    skipped) job=$skipped ;;
  #|    esac
  #|    echo "{\"jobs\": [$beside$job]}" | jq -r "$jq"
  #|    ;;
  #|"api repos/sunfmin/homebrew-tap/check-runs/90"*)
  #|    r=${2%/annotations}
  #|    of "${r##*/90}"
  #|    term "annotations $kind"
  #|    echo "[{\"annotation_level\": \"failure\", \"message\": \"$why\"}]" | jq -r "$jq"
  #|    ;;
  #|"api repos/sunfmin/homebrew-tap/check-runs/"[78]0*) echo '[]' | jq -r "$jq" ;;
  #|*)
  #|    echo "the stand-in gh has no: $*" >&2
  #|    exit 1
  #|    ;;
  #|esac
  #|

///|
/// What one cut did, `release.sh cut v1.2.3` or its modes one after the
/// other: the last one's exit code, all they printed, and the dispatches,
/// cancels, builds, tag pushes and release deletes they made, in order.
priv struct Cut {
  code : Int32
  said : String
  did : Array[String]
}

///|
/// Runs `packaging/release.sh <mode> v1.2.3`, each of `modes` in turn in one
/// tree until one fails,
/// for a tool `demo` whose origin is a repository beside it and whose tap's
/// runs go as `plan` says (`gh`), waiting `limit` seconds at most, the
/// script's own when empty. With `tagged`, origin has the tag on that commit,
/// and its release, before the cut. With `term_on`, the script is sent TERM
/// as `gh` answers that (`gh`'s `term`).
/// The tool's own release run ends
/// as `own` says. With `tag_kept`, origin refuses to have the tag taken away.
/// No network, no real tag and no
/// real time: `sleep` moves the clock `date` reads, a minute each, whatever
/// it is asked. `None` on Windows, where no release is cut.
async fn cut(
  plan : Array[String],
  modes~ : Array[String] = ["cut"],
  limit~ : String = "",
  tagged~ : Bool = false,
  term_on~ : String = "",
  own~ : String = "success",
  tag_kept~ : Bool = false,
) -> Cut? {
  guard Bench::new() is Some(bench) else { return None }
  defer @async.protect_from_cancel(() => bench.remove())
  let root = bench.root
  let repo = "\{root}/demo"
  let origin = "\{root}/origin.git"
  for dir in ["\{repo}/packaging", "\{repo}/scripts", "\{root}/gh/runs"] {
    @fs.mkdir(dir, recursive=true)
  }
  // The toolchain release.sh builds on, held as the gate holds it, so
  // scripts/moon-path asks no channel; the build's other programs beside it,
  // found only on the PATH it leaves. What the wait runs is on the PATH
  // the caller supplied. The wait sources no toolchain.
  bench.hold_moon(beside=[
    ("lipo", "#!/bin/sh\necho arm64\n"),
    ("ruby", "#!/bin/sh\n"),
  ])
  for
    program in [
      ("gh", gh),
      ("date", "#!/bin/sh\ncat \"$GH/clock\"\n"),
      (
        "sleep", "#!/bin/sh\necho $(($(cat \"$GH/clock\") + 60)) >\"$GH/clock\"\n",
      ),
    ] {
    bench.program(program.0, program.1)
  }
  for
    path in ["packaging/release.sh", "scripts/version.sh", "scripts/moon-path"] {
    @fs.write_text("\{repo}/\{path}", @fs.read_text(path))
  }
  @fs.write_text("\{repo}/moon.mod", demo_mod)
  @fs.write_text("\{root}/gh/clock", "1000\n")
  @fs.write_text("\{root}/gh/own", "\{own}\n")
  @fs.write_text("\{root}/gh/plan", plan.join("\n") + "\n")
  ignore(git(root, ["init", "--quiet", "--bare", origin]))
  @fs.write_text(
    "\{origin}/hooks/post-receive",
    "#!/bin/sh\nwhile read -r _ new ref; do\n    case $new in *[!0]*) echo \"pushed $ref\"; cat \"\{root}/gh/clock\" >\"\{root}/gh/release\" ;; *) echo \"took away $ref\" ;; esac >>\"\{root}/log\"\ndone\n",
    permission=0o755,
  )
  if tag_kept {
    @fs.write_text(
      "\{origin}/hooks/update",
      "#!/bin/sh\ncase $3 in *[!0]*) ;; *) exit 1 ;; esac\n",
      permission=0o755,
    )
  }
  ignore(git(repo, ["init", "--quiet"]))
  ignore(git(repo, ["add", "."]))
  ignore(git(repo, ["commit", "--quiet", "-m", "demo"]))
  ignore(git(repo, ["remote", "add", "origin", origin]))
  if tagged {
    ignore(git(repo, ["push", "--quiet", "origin", "HEAD:refs/tags/v1.2.3"]))
  }
  bench.clear_log()
  let mut code = 0
  let said = StringBuilder()
  for mode in modes {
    // In the background, its pid where gh's `term` reads it.
    let ran = bench.run(
      "sh packaging/release.sh \{mode} v1.2.3 2>&1 & echo $! >\"$GH/pid\"; wait $!",
      cwd=repo,
      env={
        "GH": "\{root}/gh",
        "RELEASE_WAIT_LIMIT": limit,
        "TERM_ON": term_on,
      },
    )
    code = ran.code
    said.write_string(ran.out)
    if code != 0 {
      break
    }
  }
  let did = []
  for line in bench.log() {
    for
      act in [
        ("moon build", "build"),
        ("gh workflow run", "dispatch"),
        ("gh run cancel 1 ", "cancel 1"),
        ("gh run cancel 2 ", "cancel 2"),
        ("gh run cancel 3 ", "cancel 3"),
        ("pushed refs/tags/v1.2.3", "tag"),
        ("took away refs/tags/v1.2.3", "untag"),
        ("gh release delete v1.2.3 -R sunfmin/demo --yes", "unrelease"),
      ] {
      if line.has_prefix(act.0) {
        did.push(act.1)
      }
    }
  }
  Some({ code, said: said.to_string(), did, })
}

///|
async test "the cut dispatches again a run GitHub never gave a runner, on the same build and tag, and leaves the tag once green" {
  guard cut(["lost", "lost", "ok"]) is Some(cut) else { return }
  assert_eq(cut.code, 0, msg=cut.said)
  // The tag stays. Its one push runs
  // the tool's release.yml (ADR 0019).
  assert_eq(cut.did, ["build", "tag", "dispatch", "dispatch", "dispatch"])
  assert_true(
    cut.said.contains("release: failure: The job was not acquired by Runner\n"),
    msg=cut.said,
  )
  assert_true(
    cut.said.contains("release: demo v1.2.3 is published"),
    msg=cut.said,
  )
}

///|
async test "the cut dispatches again a run whose macOS job alone was never given a runner, beside jobs green or skipped" {
  guard cut(["partly", "ok"]) is Some(cut) else { return }
  assert_eq(cut.code, 0, msg=cut.said)
  assert_eq(cut.did, ["build", "tag", "dispatch", "dispatch"], msg=cut.said)
  assert_true(
    cut.said.contains("release: failure: The job was not acquired by Runner\n"),
    msg=cut.said,
  )
}

///|
async test "the cut fails at once on a red run with a job that failed, no job, only skipped ones, or that someone stopped, and prints why" {
  for
    red in [
      (
        "red", "release: failure: Process completed with exit code 1.\nrelease: run 1 of demo v1.2.3 ended 'completed failure'\nthe failed step's log\n",
      ),
      ("stopped", "release: failure: The run was canceled\n"),
      // A job that failed is not repeated, whatever another job lacked.
      ("mixed", "ended 'completed failure'\n"),
      ("skipped", "ended 'completed failure'\n"),
      ("nojobs", "ended 'completed startup_failure'\n"),
    ] {
    guard cut([red.0, "ok"]) is Some(cut) else { return }
    assert_eq(cut.code, 1, msg=cut.said)
    // Its release goes first: left, GitHub would make it a draft once the
    // tag is gone, which the tap's mirror waits on when the next cut pushes
    // the tag again.
    assert_eq(
      cut.did,
      ["build", "tag", "dispatch", "unrelease", "untag"],
      msg=cut.said,
    )
    assert_true(cut.said.contains(red.1), msg=cut.said)
  }
}

///|
async test "a cut out of time as GitHub gave no runner exits 75, the run it last dispatched cancelled and its tag taken away" {
  // The limit passes with the third run queued, never given a runner.
  guard cut(["lost", "lost", "lost"]) is Some(late) else { return }
  assert_eq(late.code, 75, msg=late.said)
  assert_eq(
    late.did,
    [
      "build", "tag", "dispatch", "dispatch", "dispatch", "cancel 3", "unrelease",
      "untag",
    ],
    msg=late.said,
  )
  assert_true(
    late.said.contains("; GitHub gave no runner to run 1 2 3\n"),
    msg=late.said,
  )
  // A run that has ended is not cancelled, nor repeated with no time left.
  guard cut(["lost", "ok"], limit="905") is Some(ended) else { return }
  assert_eq(ended.code, 75, msg=ended.said)
  assert_eq(
    ended.did,
    ["build", "tag", "dispatch", "unrelease", "untag"],
    msg=ended.said,
  )
  // The limit passes with a run whose macOS job waits for a runner, the one
  // beside it green; or with one going on after a run that lacked a runner,
  // which took the time it needed: its jobs all have theirs, or one is
  // still running as another waits.
  for
    going in [
      (["partly"], "300", ["cancel 1"]),
      (["lost", "ok"], "1200", ["dispatch", "cancel 2"]),
      (["lost", "busy"], "1200", ["dispatch", "cancel 2"]),
    ] {
    guard cut(going.0, limit=going.1) is Some(cut) else { return }
    assert_eq(cut.code, 75, msg=cut.said)
    assert_eq(
      cut.did,
      ["build", "tag", "dispatch", ..going.2, "unrelease", "untag"],
      msg=cut.said,
    )
  }
  // In `wait` alone too, the first run queued all along.
  guard cut(["lost"], modes=["prepare", "wait"], limit="300") is Some(queued) else {
    return
  }
  assert_eq(queued.code, 75, msg=queued.said)
  assert_eq(
    queued.did,
    ["build", "tag", "dispatch", "cancel 1", "unrelease", "untag"],
    msg=queued.said,
  )
}

///|
async test "a cut that fails for more than a runner GitHub never gave exits 1, not 75" {
  for
    other in [
      // Out of time with the first run, which has its runner, or has a job
      // going on while another waits for its own; or with one a job of which
      // failed, whatever another waits for or the run before lacked.
      (["ok"], "120", ["cancel 1"]),
      (["busy"], "300", ["cancel 1"]),
      (["mixed"], "300", ["cancel 1"]),
      (["lost", "mixed"], "1200", ["dispatch", "cancel 2"]),
      // A run that ran and failed, or was cancelled, after one that lacked a
      // runner, in time or not.
      (["lost", "red"], "", ["dispatch"]),
      (["lost", "red"], "1100", ["dispatch"]),
      (["lost", "stopped"], "", ["dispatch"]),
    ] {
    guard cut(other.0, limit=other.1) is Some(cut) else { return }
    assert_eq(cut.code, 1, msg=cut.said)
    assert_eq(
      cut.did,
      ["build", "tag", "dispatch", ..other.2, "unrelease", "untag"],
      msg=cut.said,
    )
  }
  // The tool's own release run red, while the tap's waits for a runner.
  guard cut(["lost"], own="failure") is Some(own) else { return }
  assert_eq(own.code, 1, msg=own.said)
  // Its tag left on origin, someone has to take it away.
  guard cut(["lost"], limit="300", tag_kept=true) is Some(kept) else { return }
  assert_eq(kept.code, 1, msg=kept.said)
  assert_true(
    kept.said.contains("release: could not take away origin's v1.2.3"),
    msg=kept.said,
  )
  // Out of time before the run was seen, it is looked for once more.
  guard cut(["ok"], limit="0") is Some(unseen) else { return }
  assert_eq(unseen.code, 1, msg=unseen.said)
  assert_eq(
    unseen.did,
    ["build", "tag", "dispatch", "cancel 1", "unrelease", "untag"],
    msg=unseen.said,
  )
}

///|
async test "a cut that fails takes away neither a tag it did not push nor that tag's release" {
  // Origin's tag, and its release, were there before the cut: not its own.
  // (A cut that pushed the tag deletes both, the release first: the tests
  // above.)
  guard cut(["red"], tagged=true) is Some(found) else { return }
  assert_eq(found.code, 1, msg=found.said)
  assert_eq(found.did, ["build", "dispatch"], msg=found.said)
}

///|
async test "the cut in two halves: prepare builds and tags nothing; wait, after it, builds nothing and runs again a run never given a runner" {
  guard cut(["lost", "ok"], modes=["prepare", "wait"]) is Some(halves) else {
    return
  }
  assert_eq(halves.code, 0, msg=halves.said)
  assert_eq(
    halves.did,
    ["build", "tag", "dispatch", "dispatch"],
    msg=halves.said,
  )
  assert_true(
    halves.said.contains(
      "release: demo v1.2.3 is prepared: packaging/release.sh wait v1.2.3 tags and publishes it\n",
    ),
    msg=halves.said,
  )
  assert_true(
    halves.said.contains("release: demo v1.2.3 is published"),
    msg=halves.said,
  )
  // Not prepared at this commit, it tags nothing.
  guard cut(["ok"], modes=["wait"]) is Some(unprepared) else { return }
  assert_eq(unprepared.code, 1, msg=unprepared.said)
  assert_eq(unprepared.did, [], msg=unprepared.said)
  assert_true(
    unprepared.said.contains(
      "is not prepared at this commit: packaging/release.sh prepare v1.2.3",
    ),
    msg=unprepared.said,
  )
}

///|
async test "a wait ended by TERM leaves the tag and the run while the run goes on, and takes the tag and its release away when the run is red" {
  // TERM leaves an active run with its tag so it can finish.
  guard cut(["ok"], modes=["prepare", "wait"], term_on="ok queued")
    is Some(going) else {
    return
  }
  assert_eq(going.code, 143, msg=going.said)
  assert_eq(going.did, ["build", "tag", "dispatch"], msg=going.said)
  assert_true(
    going.said.contains("release: stopped: demo v1.2.3 is left to its run"),
    msg=going.said,
  )
  // Its run red, nothing would publish the tag: the tag goes first, then
  // the release its push made.
  guard cut(
      ["lost", "ok"],
      modes=["prepare", "wait"],
      term_on="annotations lost",
    )
    is Some(red) else {
    return
  }
  assert_eq(red.code, 143, msg=red.said)
  assert_eq(
    red.did,
    ["build", "tag", "dispatch", "untag", "unrelease"],
    msg=red.said,
  )
}

///|
async test "a cut whose own release run ends red fails at once, naming that run and its failed step, and cancels the tap's" {
  guard cut(["ok"], modes=["prepare", "wait"], own="failure") is Some(red) else {
    return
  }
  assert_eq(red.code, 1, msg=red.said)
  assert_eq(
    red.did,
    ["build", "tag", "dispatch", "cancel 1", "unrelease", "untag"],
    msg=red.said,
  )
  assert_true(
    red.said.contains(
      "https://github.com/sunfmin/demo/actions/runs/501 ended 'failure'",
    ),
    msg=red.said,
  )
  assert_true(
    red.said.contains("release: linux-arm64 ended failure: Verify\n"),
    msg=red.said,
  )
}

///|
/// The scripts of `workflow`'s `run: |` steps, in order.
fn run_steps(workflow : String) -> Array[String] {
  let steps = []
  let mut step : StringBuilder? = None
  for line in workflow.split("\n") {
    if line == "        run: |" {
      step = Some(StringBuilder())
    } else if step is Some(script) {
      if line.has_prefix("          ") || line == "" {
        script.write_string(line.trim_start().to_owned() + "\n")
      } else {
        steps.push(script.to_string())
        step = None
      }
    }
  }
  if step is Some(script) {
    steps.push(script.to_string())
  }
  steps
}

///|
async test "release.yml's steps write only under _build: a tool with packages named verify, bin, pkg and dist releases, its tree left as it was" {
  guard Bench::new() is Some(bench) else { return }
  defer @async.protect_from_cancel(() => bench.remove())
  let root = bench.root
  let repo = "\{root}/demo"
  let packages = ["verify", "bin", "pkg", "dist"]
  for dir in ["packaging", "scripts", ..packages] {
    @fs.mkdir("\{repo}/\{dir}", recursive=true)
  }
  @fs.mkdir("\{root}/gh/assets", recursive=true)
  for name in packages {
    @fs.write_text("\{repo}/\{name}/\{name}.mbt", name)
  }
  for
    path in ["packaging/release.sh", "scripts/version.sh", "scripts/moon-path"] {
    @fs.write_text("\{repo}/\{path}", @fs.read_text(path), permission=0o755)
  }
  @fs.write_text("\{repo}/moon.mod", demo_mod)
  @fs.write_text("\{repo}/README.md", "demo")
  @fs.write_text(
    "\{repo}/.gitignore",
    @fs.read_text("skeleton/templates/gitignore.tmpl"),
  )
  ignore(git(repo, ["init", "--quiet"]))
  ignore(git(repo, ["add", "."]))
  ignore(git(repo, ["commit", "--quiet", "-m", "demo"]))
  bench.hold_moon()
  bench.program("gh", gh)
  @fs.write_text("\{root}/gh/tag", "")
  @fs.write_text("\{root}/env", "")
  let workflow = @fs.read_text(".github/workflows/release.yml")
  // The one directory, named in the workflow's `env`.
  let out = workflow
    .split("\n")
    .find_first(line => line.has_prefix("  OUT: "))
    .map(line => line.to_owned().replace(old="  OUT: ", new=""))
    .unwrap_or("")
  let steps = run_steps(workflow)
  for i, step in steps {
    if i == steps.length() - 1 {
      // The publish job: the archive this platform made, alone, and the
      // two others'.
      assert_eq(@fs.readdir("\{repo}/\{out}/dist"), [
        "demo-1.2.3-linux-x86_64.tar.gz",
      ])
      for other in ["linux-arm64.tar.gz", "windows-x86_64.zip"] {
        @fs.write_text("\{repo}/\{out}/dist/demo-1.2.3-\{other}", other)
      }
    }
    @fs.write_text(
      "\{root}/step",
      step
      .replace_all(old="${{ matrix.os }}", new="linux")
      .replace_all(old="${{ matrix.arch }}", new="x86_64"),
      create_mode=CreateOrTruncate,
    )
    // As a runner does: what a step put in GITHUB_ENV is the next's
    // environment.
    let ran = bench.run(
      "while IFS= read -r set; do export \"$set\"; done <\"$GITHUB_ENV\"; exec bash -e \"$STEP\" 2>&1",
      cwd=repo,
      env={
        "GITHUB_ENV": "\{root}/env",
        "STEP": "\{root}/step",
        "TAG": "v1.2.3",
        "OUT": out,
        "GH": "\{root}/gh",
        "GH_REPO": "sunfmin/demo",
      },
    )
    assert_eq(ran.code, 0, msg="\{step}\n\{ran.out}")
  }
  assert_eq(@fs.readdir("\{root}/gh/assets").length(), 4)
  assert_eq(git(repo, ["status", "--porcelain", "--ignored"]), "!! _build/")
  assert_true(out.has_prefix("_build/"), msg="OUT: \{out}")
  // What the actions carry between the jobs is that directory's archives.
  let paths = workflow
    .split("\n")
    .map(line => line.trim().to_owned())
    .filter(line => line.has_prefix("path: "))
    .collect()
  assert_eq(paths, ["path: ${{ env.OUT }}/dist/*", "path: ${{ env.OUT }}/dist"])
}

///|
/// What one `release.sh publish v1.2.3 dist` left: its exit code, all it
/// printed, the release's state (`draft`, `published`, or empty when there
/// is none) and the files it holds.
priv struct Published {
  code : Int32
  said : String
  release : String
  assets : Array[String]
}

///|
/// Runs `packaging/release.sh publish v1.2.3 dist` for a tool `demo`, its
/// dist holding the three archives, against a GitHub (`gh`)
/// where the release is `release` (`draft`, `published`, or empty for none)
/// and origin has the tag when `tag` holds. `None` on Windows, where no
/// release is published.
async fn publish(
  release : String,
  tag~ : Bool = true,
  windows~ : Bool = true,
) -> Published? {
  guard Bench::new() is Some(bench) else { return None }
  defer @async.protect_from_cancel(() => bench.remove())
  let root = bench.root
  let repo = "\{root}/demo"
  for dir in ["\{repo}/packaging", "\{repo}/dist", "\{root}/gh/assets"] {
    @fs.mkdir(dir, recursive=true)
  }
  // gh as the runner has it, on PATH: publish runs no toolchain.
  bench.program("gh", gh)
  @fs.write_text(
    "\{repo}/packaging/release.sh",
    @fs.read_text("packaging/release.sh"),
  )
  @fs.write_text("\{repo}/moon.mod", demo_mod)
  for
    archive in [
      "demo-1.2.3-linux-x86_64.tar.gz", "demo-1.2.3-linux-arm64.tar.gz", "demo-1.2.3-windows-x86_64.zip",
    ] {
    if windows || !archive.has_suffix(".zip") {
      @fs.write_text("\{repo}/dist/\{archive}", archive)
    }
  }
  if release != "" {
    @fs.write_text("\{root}/gh/release", "\{release}\n")
  }
  if tag {
    @fs.write_text("\{root}/gh/tag", "")
  }
  let ran = bench.run(
    "exec sh packaging/release.sh publish v1.2.3 dist 2>&1",
    cwd=repo,
    env={ "GH": "\{root}/gh" },
  )
  let state = @fs.read_text("\{root}/gh/release") catch { _ => "" }
  let assets = @fs.readdir("\{root}/gh/assets")
  Some({
    code: ran.code,
    said: ran.out + bench.log().map(line => line + "\n").join(""),
    release: state.trim().to_owned(),
    assets,
  })
}

///|
async test "publish leaves the release published, holding every archive and SHA256SUMS: a draft a failed cut left, one published, or none" {
  for release in ["draft", "published", ""] {
    guard publish(release) is Some(done) else { return }
    assert_eq(done.code, 0, msg=done.said)
    assert_eq(done.release, "published", msg=done.said)
    let want = [
      "SHA256SUMS", "demo-1.2.3-linux-arm64.tar.gz", "demo-1.2.3-linux-x86_64.tar.gz",
      "demo-1.2.3-windows-x86_64.zip",
    ]
    assert_eq(
      done.assets.length(),
      want.length(),
      msg="\{done.assets.join(" ")}",
    )
    for file in want {
      assert_true(
        done.assets.contains(file),
        msg="\{file}: \{done.assets.join(" ")}",
      )
    }
    assert_true(
      done.said.contains("  demo-1.2.3-windows-x86_64.zip\n"),
      msg=done.said,
    )
  }
}

///|
async test "publish refuses an incomplete release before uploading any assets" {
  guard publish("", windows=false) is Some(done) else { return }
  assert_true(done.code != 0, msg=done.said)
  assert_true(
    done.said.contains("demo-1.2.3-windows-x86_64.zip"),
    msg=done.said,
  )
  assert_eq(done.release, "", msg=done.said)
  assert_eq(done.assets, [])
}

///|
async test "publish makes no tag: a draft whose tag origin lacks stays a draft, and it fails" {
  guard publish("draft", tag=false) is Some(done) else { return }
  assert_true(done.code != 0, msg=done.said)
  assert_eq(done.release, "draft", msg=done.said)
}

///|
/// The `moon.mod` of the tool `demo` the cut and publish run on: a
/// description the formula can carry.
let demo_mod : String =
  #|name = "sunfmin/demo"
  #|
  #|description = "Keeps an agent's plans between its sessions"

///|
/// What one `release.sh dry out` left: its exit code, all it printed, the
/// formula it wrote (empty when none), and whether it built.
priv struct Dry {
  code : Int32
  said : String
  formula : String
  built : Bool
}

///|
/// Runs `packaging/release.sh dry out` for a tool `demo` whose `moon.mod`
/// says `description`, and whose `skills/demo/SKILL.md` holds `skill` (none
/// when empty), on stand-ins: a `moon` whose binary says a development
/// version, and `lipo` and `ruby`. `None` on Windows, where no formula is
/// written.
async fn dry(description : String, skill~ : String = "") -> Dry? {
  guard Bench::new() is Some(bench) else { return None }
  defer @async.protect_from_cancel(() => bench.remove())
  let repo = "\{bench.root}/demo"
  for dir in ["\{repo}/packaging", "\{repo}/scripts", "\{repo}/skills/demo"] {
    @fs.mkdir(dir, recursive=true)
  }
  bench.hold_moon(beside=[
    (
      "moon",
      recorder.replace(old="\"$RELEASE_VERSION\" >", new="\"0.1.0+0.dirty\" >"),
    ),
    ("lipo", "#!/bin/sh\necho arm64\n"),
    ("ruby", "#!/bin/sh\n"),
  ])
  for
    path in ["packaging/release.sh", "scripts/version.sh", "scripts/moon-path"] {
    @fs.write_text("\{repo}/\{path}", @fs.read_text(path))
  }
  @fs.write_text(
    "\{repo}/moon.mod",
    "name = \"sunfmin/demo\"\n\nversion = \"0.1.0\"\n\ndescription = \"\{description}\"\n",
  )
  if skill != "" {
    @fs.write_text("\{repo}/skills/demo/SKILL.md", skill)
  }
  bench.clear_log()
  let ran = bench.run("exec sh packaging/release.sh dry out 2>&1", cwd=repo)
  let formula = @fs.read_text("\{repo}/out/demo.rb") catch { _ => "" }
  let built = bench.log().iter().any(line => line.has_prefix("moon build"))
  Some({ code: ran.code, said: ran.out, formula, built, })
}

///|
async test "the release refuses a desc the formula cannot carry, naming the rule, before it builds" {
  for
    bad in [
      ("", "is empty"),
      ("Keeps " + "an agent's plans ".repeat(5), "more than Homebrew's 80"),
      ("Demo keeps an agent's plans", "starts with the tool's name"),
      ("A binary that keeps an agent's plans", "says how the tool is made"),
      ("Parses a command line of plans", "says how the tool is made"),
      ("Keeps an agent's plans.", "ends with a period"),
    ] {
    guard dry(bad.0) is Some(dry) else { return }
    assert_eq(dry.code, 1, msg=dry.said)
    assert_true(dry.said.contains(bad.1), msg=dry.said)
    assert_true(dry.said.contains("tide-cli help release"), msg=dry.said)
    assert_true(!dry.built, msg=dry.said)
  }
}

///|
async test "the formula selects a signed Mac build or the matching tagged Linux archive" {
  guard dry("Keeps an agent's plans") is Some(done) else { return }
  assert_eq(done.code, 0, msg=done.said)
  let base = "https://github.com/sunfmin/demo/releases/download/v0.1.0+0.dirty/demo-0.1.0+0.dirty-linux"
  for
    line in [
      "on_macos do\n    depends_on arch: :arm64\n    url \"@URL@\"\n    sha256 \"@SHA256@\"",
      "on_linux do\n    on_arm do\n      url \"\{base}-arm64.tar.gz\"\n      sha256 \"@LINUX_ARM64_SHA256@\"",
      "on_intel do\n      url \"\{base}-x86_64.tar.gz\"\n      sha256 \"@LINUX_X86_64_SHA256@\"",
    ] {
    assert_true(done.formula.contains(line), msg=done.formula)
  }
}

///|
async test "the release marks the formula an agent's, with when to reach for it, exactly when the tool has a skill" {
  let desc = "Rules and generator for MoonBit CLIs whose help is the manual agents read first"
  guard dry(desc) is Some(plain) else { return }
  assert_eq(plain.code, 0, msg=plain.said)
  assert_true(
    plain.formula.has_prefix("class Demo < Formula\n  desc \"\{desc}\"\n"),
    msg=plain.formula,
  )
  assert_true(!plain.formula.contains("# audience"), msg=plain.formula)
  // Its one home is the skill's front matter, folded over lines there.
  let skill =
    #|---
    #|name: demo
    #|description: >-
    #|  Use when an agent must keep its plans
    #|  between sessions.
    #|---
    #|
    #|# demo
  guard dry(desc, skill~) is Some(agent) else { return }
  assert_eq(agent.code, 0, msg=agent.said)
  assert_true(
    agent.formula.has_prefix(
      "class Demo < Formula\n  # audience: agent\n  # agent-when: Use when an agent must keep its plans between sessions.\n  desc \"\{desc}\"\n",
    ),
    msg=agent.formula,
  )
  // A skill that does not say when is refused, before the build.
  guard dry(
      desc,
      skill="---\nname: demo\ndescription: Plans for an agent.\n---\n",
    )
    is Some(vague) else {
    return
  }
  assert_eq(vague.code, 1, msg=vague.said)
  assert_true(
    vague.said.contains("does not begin with 'Use when'"),
    msg=vague.said,
  )
  assert_true(!vague.built, msg=vague.said)
}

///|
async test "the release accepts 150 skill characters and refuses 151 before building" {
  for unit in ["x", "é", "海", "🌊"] {
    // Nine characters in "Use when " plus 141, regardless of UTF-8 width.
    let tail = unit.repeat(141)
    let desc = "Keeps an agent's plans"
    let exact = "---\ndescription: \"Use when \{tail}\"\n---\n"
    guard dry(desc, skill=exact) is Some(ok) else { return }
    assert_eq(ok.code, 0, msg=ok.said)
    assert_true(ok.formula.contains("# agent-when: Use when \{tail}\n"))
    let long = "---\ndescription: >-\n  Use when\n  \{tail}!\n---\n"
    guard dry(desc, skill=long) is Some(bad) else { return }
    assert_eq(bad.code, 1, msg=bad.said)
    for
      text in [
        "skills/demo/SKILL.md", "151 characters", "150", "tide-cli help release",
      ] {
      assert_true(bad.said.contains(text), msg=bad.said)
    }
    assert_true(!bad.built, msg=bad.said)
  }
}
