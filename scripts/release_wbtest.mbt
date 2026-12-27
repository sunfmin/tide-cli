///|
/// The release commands of the workflow's gh. --verify-tag checks for
/// the name on origin, including when it names an annotated tag. Uploading
/// to a draft leaves it a draft until the publisher edits it.
let gh : String =
  #|#!/bin/sh
  #|echo "gh $*" >>"$LOG"
  #|[ "$3" = v1.2.3 ] || exit 1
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
    @scratch.write_fixture(
      "\{repo}/\{path}",
      @fs.read_text(path),
      executable=true,
    )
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
  // The Mac check runs only on pull requests. Only the archive jobs
  // below it run on a tag or supply files to publish.
  let (mac, archives) = workflow.split_once("\n  build:\n").unwrap()
  for
    line in [
      "if: github.event_name == 'pull_request'", "runs-on: macos-15", "Xcode_26",
      "packaging/release.sh build ", "new probe --dir ", "probe/.git",
    ] {
    assert_true(mac.contains(line), msg=line)
  }
  let steps = run_steps(archives.to_owned())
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
async test "publish leaves the release published, holding every archive and SHA256SUMS: a draft, one published, or none" {
  for release in ["draft", "published", ""] {
    guard publish(release) is Some(done) else { return }
    assert_eq(done.code, 0, msg=done.said)
    assert_eq(done.release, "published", msg=done.said)
    if release == "" {
      assert_true(done.said.contains("macOS 14.0 or later"), msg=done.said)
    }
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
/// The workflow's demo tool has a description the formula can carry.
let demo_mod : String =
  #|name = "sunfmin/demo"
  #|
  #|description = "Keeps an agent's plans between its sessions"

///|
/// What `build` or `dry` left, including the commands the bench recorded.
priv struct MacBuild {
  code : Int32
  said : String
  formula : String
  built : Bool
}

///|
/// Run the Mac packaging script for `demo` with a caller's deployment target
/// and a binary whose minimum and imports the stand-ins report.
async fn mac_build(
  description : String,
  skill~ : String = "",
  command~ : String = "dry",
  minos~ : String = "14.0",
  chdir~ : String = "_posix_spawn_file_actions_addchdir_np",
) -> MacBuild? {
  guard Bench::new() is Some(bench) else { return None }
  defer @async.protect_from_cancel(() => bench.remove())
  let repo = "\{bench.root}/demo"
  for dir in ["\{repo}/packaging", "\{repo}/scripts", "\{repo}/skills/demo"] {
    @fs.mkdir(dir, recursive=true)
  }
  bench.hold_moon(beside=[
    (
      "moon",
      recorder.replace(
        old="\"moon build\")",
        new=(
          #|"moon build")
          #|    echo "target $MACOSX_DEPLOYMENT_TARGET" >>"$LOG"
          #|    : "${RELEASE_VERSION:=0.1.0+0.dirty}"
        ),
      ),
    ),
    ("lipo", "#!/bin/sh\necho arm64\n"),
    (
      "vtool",
      (
        #|#!/bin/sh
        #|[ "$*" = "-show-build out/demo" ] || exit 2
        #|echo " platform MACOS"
        #|echo "    minos $MINOS"
        #|echo "      sdk 26.0"
      ),
    ),
    (
      "nm", "#!/bin/sh\n[ \"$*\" = \"-u out/demo\" ] || exit 2\necho \"$CHDIR\"\n",
    ),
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
  let ran = bench.run(
    "exec sh packaging/release.sh \{command} out 2>&1",
    cwd=repo,
    env={ "MACOSX_DEPLOYMENT_TARGET": "26.0", "MINOS": minos, "CHDIR": chdir },
  )
  let formula = @fs.read_text("\{repo}/out/demo.rb") catch { _ => "" }
  let log = bench.log()
  let built = log.iter().any(line => line.has_prefix("moon build"))
  Some({ code: ran.code, said: ran.out + log.join("\n"), formula, built, })
}

///|
async test "build and dry target macOS 14.0 with their own MoonBit cache" {
  for command in ["build v1.2.3", "dry"] {
    guard mac_build("Keeps an agent's plans", command~) is Some(done) else {
      return
    }
    assert_eq(done.code, 0, msg=done.said)
    assert_true(done.said.contains("target 14.0"), msg=done.said)
    assert_true(
      done.said.contains("--target-dir _build/macos-14.0"),
      msg=done.said,
    )
  }
}

///|
async test "the Mac build refuses a different or missing minimum and a stale runtime linked at 14.0" {
  let desc = "Keeps an agent's plans"
  for minos in ["26.0", "13.0", ""] {
    guard mac_build(desc, minos~) is Some(done) else { return }
    assert_eq(done.code, 1, msg=done.said)
    assert_true(done.said.contains("minos '\{minos}'"), msg=done.said)
    assert_true(done.said.contains("expected 14.0"), msg=done.said)
    assert_eq(done.formula, "")
  }
  let chdir = "_posix_spawn_file_actions_addchdir"
  guard mac_build(desc, command="build v1.2.3", chdir~) is Some(stale) else {
    return
  }
  assert_eq(stale.code, 1, msg=stale.said)
  assert_true(stale.said.contains(chdir), msg=stale.said)
  assert_eq(stale.formula, "")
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
    guard mac_build(bad.0) is Some(dry) else { return }
    assert_eq(dry.code, 1, msg=dry.said)
    assert_true(dry.said.contains(bad.1), msg=dry.said)
    assert_true(dry.said.contains("tide-cli help release"), msg=dry.said)
    assert_true(!dry.built, msg=dry.said)
  }
}

///|
async test "the formula selects a signed Mac build or the matching tagged Linux archive" {
  guard mac_build("Keeps an agent's plans") is Some(done) else { return }
  assert_eq(done.code, 0, msg=done.said)
  let base = "https://github.com/sunfmin/demo/releases/download/v0.1.0+0.dirty/demo-0.1.0+0.dirty-linux"
  for
    line in [
      "on_macos do\n    depends_on arch: :arm64\n    depends_on macos: :sonoma\n    url \"@URL@\"\n    sha256 \"@SHA256@\"",
      "on_linux do\n    on_arm do\n      url \"\{base}-arm64.tar.gz\"\n      sha256 \"@LINUX_ARM64_SHA256@\"",
      "on_intel do\n      url \"\{base}-x86_64.tar.gz\"\n      sha256 \"@LINUX_X86_64_SHA256@\"",
    ] {
    assert_true(done.formula.contains(line), msg=done.formula)
  }
}

///|
async test "the release marks the formula an agent's, with when to reach for it, exactly when the tool has a skill" {
  let desc = "Rules and generator for MoonBit CLIs whose help is the manual agents read first"
  guard mac_build(desc) is Some(plain) else { return }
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
  guard mac_build(desc, skill~) is Some(agent) else { return }
  assert_eq(agent.code, 0, msg=agent.said)
  assert_true(
    agent.formula.has_prefix(
      "class Demo < Formula\n  # audience: agent\n  # agent-when: Use when an agent must keep its plans between sessions.\n  desc \"\{desc}\"\n",
    ),
    msg=agent.formula,
  )
  // A skill that does not say when is refused, before the build.
  guard mac_build(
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
    guard mac_build(desc, skill=exact) is Some(ok) else { return }
    assert_eq(ok.code, 0, msg=ok.said)
    assert_true(ok.formula.contains("# agent-when: Use when \{tail}\n"))
    let long = "---\ndescription: >-\n  Use when\n  \{tail}!\n---\n"
    guard mac_build(desc, skill=long) is Some(bad) else { return }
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
