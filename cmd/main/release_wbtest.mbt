///|
/// `moon`: its `build` makes a binary that says the version it was built at.
let moon_stand_in : String =
  #|#!/bin/sh
  #|echo "moon $*" >>"$LOG"
  #|[ "$1" = version ] && { echo "moon 0.1.0 (stand-in)"; exit 0; }
  #|[ "$1" = build ] || exit 0
  #|printf '#!/bin/sh\necho "demo %s"\n' "$RELEASE_VERSION" >"$HOME/main.exe"
  #|chmod +x "$HOME/main.exe"
  #|echo "built native $HOME/main.exe"
  #|

///|
/// `gh`, answering as GitHub does of the runs dispatched to it, its `--jq`
/// applied by jq. `$GH/plan` names how each run goes, a line a run:
///
/// - `ok`: its step runs, and it ends green 195s after its dispatch;
/// - `red`: its step fails, 60s after;
/// - `lost`: GitHub gives it no runner, and fails it 903s after;
/// - `stopped`: someone cancels it in the queue, 60s after;
/// - `nojobs`: its workflow does not start, so it has no job.
///
/// The tool's own release is there while `$GH/release` is: origin's hook
/// makes it when the tag is pushed, as the tool's release.yml does.
///
/// The first list after a dispatch and the first read of a run's jobs fail,
/// as GitHub's API at times does, the error's body on stdout, where `gh api`
/// prints it.
let gh_stand_in : String =
  #|#!/bin/sh
  #|echo "gh $*" >>"$LOG"
  #|for a in "$@"; do jq=$a; done # --jq's filter comes last
  #|flaky() { [ -f "$GH/$1" ] || { : >"$GH/$1"; echo '{"message": "Server Error"}'; echo "gh: HTTP 502" >&2; exit 1; }; }
  #|now=$(cat "$GH/clock")
  #|count=$(ls "$GH/runs" | wc -l | tr -d ' ')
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
  #|"run cancel") ;;
  #|"release view") [ -f "$GH/release" ] || { echo "release not found" >&2; exit 1; } ;;
  #|"release delete") rm "$GH/release" ;;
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
/// What one `release.sh cut v1.2.3` did: its exit code, all it printed, and
/// the dispatches, cancels, builds, tag pushes and release deletes it made, in
/// order.
priv struct Cut {
  code : Int32
  said : String
  did : Array[String]
}

///|
/// Runs `packaging/release.sh cut v1.2.3` for a tool `demo` whose origin is a
/// repository beside it and whose tap's runs go as `plan` says
/// (`gh_stand_in`), waiting `limit` seconds at most, the script's own when
/// empty. With `tagged`, origin has the tag on that commit, and its release,
/// before the cut. No network, no real tag and no real time: `sleep` moves
/// the clock `date` reads, a minute each, whatever it is asked. `None` on
/// Windows, where no release is cut.
async fn cut(
  plan : Array[String],
  limit~ : String = "",
  tagged~ : Bool = false,
) -> Cut? {
  if @env.get_env_var("OS") is Some("Windows_NT") {
    println("not run: no release is cut on Windows")
    return None
  }
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  // The toolchain release.sh builds on, held as the gate holds it, so
  // scripts/moon-path asks no channel: the stand-ins are its programs.
  let bin = "\{root}/home/.moon/bin"
  let repo = "\{root}/demo"
  let origin = "\{root}/origin.git"
  for dir in [bin, "\{repo}/packaging", "\{repo}/scripts", "\{root}/gh/runs"] {
    @fs.mkdir(dir, recursive=true)
  }
  for
    program in [
      ("moon", moon_stand_in),
      ("moonc", "#!/bin/sh\necho 'v0.0.0 (stand-in)'\n"),
      ("gh", gh_stand_in),
      ("lipo", "#!/bin/sh\necho arm64\n"),
      ("ruby", "#!/bin/sh\n"),
      ("date", "#!/bin/sh\ncat \"$GH/clock\"\n"),
      (
        "sleep", "#!/bin/sh\necho $(($(cat \"$GH/clock\") + 60)) >\"$GH/clock\"\n",
      ),
    ] {
    @fs.write_text("\{bin}/\{program.0}", program.1, permission=0o755)
  }
  for
    path in ["packaging/release.sh", "scripts/version.sh", "scripts/moon-path"] {
    @fs.write_text("\{repo}/\{path}", @fs.read_text(path))
  }
  @fs.write_text("\{repo}/moon.mod", "name = \"sunfmin/demo\"\n")
  @fs.write_text("\{root}/gh/clock", "1000\n")
  @fs.write_text("\{root}/gh/plan", plan.join("\n") + "\n")
  @fs.write_text("\{root}/log", "")
  ignore(git(root, ["init", "--quiet", "--bare", origin]))
  @fs.write_text(
    "\{origin}/hooks/post-receive",
    "#!/bin/sh\nwhile read -r _ new ref; do\n    case $new in *[!0]*) echo \"pushed $ref\"; : >\"\{root}/gh/release\" ;; *) echo \"took away $ref\" ;; esac >>\"\{root}/log\"\ndone\n",
    permission=0o755,
  )
  ignore(git(repo, ["init", "--quiet"]))
  ignore(git(repo, ["add", "."]))
  ignore(git(repo, ["commit", "--quiet", "-m", "demo"]))
  ignore(git(repo, ["remote", "add", "origin", origin]))
  if tagged {
    ignore(git(repo, ["push", "--quiet", "origin", "HEAD:refs/tags/v1.2.3"]))
    @fs.write_text("\{root}/log", "")
  }
  let ran = @process.run(
    "/bin/sh",
    ["-c", "exec sh packaging/release.sh cut v1.2.3 2>&1"],
    cwd=repo,
    inherit_env=false,
    extra_env={
      "HOME": "\{root}/home",
      "PATH": "/usr/bin:/bin",
      "GH": "\{root}/gh",
      "LOG": "\{root}/log",
      "RELEASE_WAIT_LIMIT": limit,
      "TIDE_CLI_MOON_HOME": "\{root}/home/.moon",
      "TIDE_CLI_MOON": "moon 0.1.0 (stand-in)",
      "TIDE_CLI_MOONC": "v0.0.0 (stand-in)",
    },
    stdout=Collect,
    accepted_exit_code=_ => true,
  )
  let did = []
  for line in @fs.read_text("\{root}/log").split("\n") {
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
  Some({ code: ran.exit_code, said: ran.stdout_text(), did, })
}

///|
async test "the cut dispatches again a run GitHub never gave a runner, on the same build and tag, and leaves the tag once green" {
  guard cut(["lost", "lost", "ok"]) is Some(cut) else { return }
  assert_eq(cut.code, 0, msg=cut.said)
  // The tag stays: factorium tags the same commit, and its one push runs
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
async test "the cut fails at once on a red run that GitHub started or someone stopped, and prints why" {
  for
    red in [
      (
        "red", "release: failure: Process completed with exit code 1.\nrelease: run 1 of demo v1.2.3 ended 'completed failure'\nthe failed step's log\n",
      ),
      ("stopped", "release: failure: The run was canceled\n"),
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
async test "a cut out of time cancels the run it last dispatched, then takes its tag away" {
  guard cut(["lost", "lost", "lost"]) is Some(late) else { return }
  assert_eq(late.code, 1, msg=late.said)
  assert_eq(
    late.did,
    [
      "build", "tag", "dispatch", "dispatch", "dispatch", "cancel 3", "unrelease",
      "untag",
    ],
    msg=late.said,
  )
  assert_true(
    late.said.contains("; GitHub gave no runner to run 1 2\n"),
    msg=late.said,
  )
  // A run that has ended is not cancelled, nor repeated with no time left.
  guard cut(["lost", "ok"], limit="905") is Some(ended) else { return }
  assert_eq(ended.code, 1, msg=ended.said)
  assert_eq(
    ended.did,
    ["build", "tag", "dispatch", "unrelease", "untag"],
    msg=ended.said,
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
/// `gh`, answering as GitHub does of this repo's release v1.2.3:
/// `$GH/release` holds `draft` or `published`, none while there is no
/// release, `$GH/assets` its files, and `$GH/tag` is there while origin has
/// the tag, which `--verify-tag` requires. As GitHub does, an upload leaves a
/// draft a draft.
let gh_releases_stand_in : String =
  #|#!/bin/sh
  #|echo "gh $*" >>"$LOG"
  #|case " $* " in
  #|*" --verify-tag "*) [ -f "$GH/tag" ] || { echo "tag v1.2.3 doesn't exist in the repo" >&2; exit 1; } ;;
  #|esac
  #|assets() { while [ "$1" != -- ]; do shift; done; shift; cp -- "$@" "$GH/assets/"; }
  #|case "$1 $2" in
  #|"release view") [ -f "$GH/release" ] || { echo "release not found" >&2; exit 1; } ;;
  #|"release upload") [ -f "$GH/release" ] || exit 1; assets "$@" ;;
  #|"release create") [ ! -f "$GH/release" ] || exit 1; echo published >"$GH/release"; assets "$@" ;;
  #|"release edit")
  #|    [ -f "$GH/release" ] || exit 1
  #|    case " $* " in *" --draft=false "*) echo published >"$GH/release" ;; esac
  #|    ;;
  #|*)
  #|    echo "the stand-in gh has no: $*" >&2
  #|    exit 1
  #|    ;;
  #|esac
  #|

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
/// dist holding the three archives, against a GitHub (`gh_releases_stand_in`)
/// where the release is `release` (`draft`, `published`, or empty for none)
/// and origin has the tag when `tag` holds. `None` on Windows, where no
/// release is published.
async fn publish(release : String, tag~ : Bool = true) -> Published? {
  if @env.get_env_var("OS") is Some("Windows_NT") {
    println("not run: no release is published from Windows")
    return None
  }
  let root = scratch()
  defer @async.protect_from_cancel(() => remove_scratch(root))
  let bin = "\{root}/bin"
  let repo = "\{root}/demo"
  for dir in [bin, "\{repo}/packaging", "\{repo}/dist", "\{root}/gh/assets"] {
    @fs.mkdir(dir, recursive=true)
  }
  @fs.write_text("\{bin}/gh", gh_releases_stand_in, permission=0o755)
  @fs.write_text(
    "\{repo}/packaging/release.sh",
    @fs.read_text("packaging/release.sh"),
  )
  @fs.write_text("\{repo}/moon.mod", "name = \"sunfmin/demo\"\n")
  for
    archive in [
      "demo-1.2.3-linux-x86_64.tar.gz", "demo-1.2.3-linux-arm64.tar.gz", "demo-1.2.3-windows-x86_64.zip",
    ] {
    @fs.write_text("\{repo}/dist/\{archive}", archive)
  }
  if release != "" {
    @fs.write_text("\{root}/gh/release", "\{release}\n")
  }
  if tag {
    @fs.write_text("\{root}/gh/tag", "")
  }
  @fs.write_text("\{root}/log", "")
  let ran = @process.run(
    "/bin/sh",
    ["-c", "exec sh packaging/release.sh publish v1.2.3 dist 2>&1"],
    cwd=repo,
    inherit_env=false,
    extra_env={
      "HOME": "\{root}/home",
      // gh as the runner has it, on PATH: publish runs no toolchain. And
      // sha256sum is in /sbin on macOS.
      "PATH": "\{bin}:/usr/bin:/bin:/usr/sbin:/sbin",
      "GH": "\{root}/gh",
      "LOG": "\{root}/log",
    },
    stdout=Collect,
    accepted_exit_code=_ => true,
  )
  let state = @fs.read_text("\{root}/gh/release") catch { _ => "" }
  let assets = @fs.readdir("\{root}/gh/assets")
  Some({
    code: ran.exit_code,
    said: ran.stdout_text() + @fs.read_text("\{root}/log"),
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
async test "publish makes no tag: a draft whose tag origin lacks stays a draft, and it fails" {
  guard publish("draft", tag=false) is Some(done) else { return }
  assert_true(done.code != 0, msg=done.said)
  assert_eq(done.release, "draft", msg=done.said)
}
