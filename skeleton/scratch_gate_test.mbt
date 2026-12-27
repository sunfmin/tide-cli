///|
/// The skeleton's gate.sh from the scratch directory it gives its tests to
/// its check of it after them.
fn scratch_block() -> String raise {
  let gate = @skeleton.files("demo")
    .iter()
    .find_first(f => f.0 == "gate.sh")
    .map(f => f.1)
    .unwrap_or("")
  let last = "\nscripts/scratch-left.sh check\n"
  guard gate.find("TIDE_CLI_SCRATCH=") is Some(start) &&
    gate.find(last) is Some(end) else {
    fail("no scratch block:\n\{gate}")
  }
  gate[start:end + last.length()].to_owned()
}

///|
test "a new tool carries tide-cli's scratch package, its prefix the tool's name" {
  let files = @skeleton.files("demo")
  let body = (path : String) => {
    guard files.iter().find_first(f => f.0 == path) is Some(file) else {
      fail("no \{path}")
    }
    guard @skeleton.unheaded(path, file.1) is Some((_, body)) else {
      fail("\{path} is not headed")
    }
    body
  }
  let scratch = body("scratch/scratch.mbt")
  assert_true(
    scratch.contains("\npub let prefix : String = \"demo-\"\n"),
    msg=scratch,
  )
  assert_true(!scratch.contains("tide-cli"), msg=scratch)
  assert_false(files.any(f => f.0 == "scratch/fixture.mbt"))
  assert_true(body("scratch/scratch_test.mbt").contains("@scratch.with_dir"))
  assert_true(body("scratch/scratch_wbtest.mbt").contains("rm_command("))
  assert_true(body("scratch/moon.pkg").contains("moonbitlang/core/async/fs"))
  assert_true(body("scripts/scratch-left.sh").has_prefix("#!/bin/sh\n"))
  guard files.iter().find_first(f => f.0 == "scripts/scratch-left.sh")
    is Some((_, _, executable)) else {
    fail("no scripts/scratch-left.sh")
  }
  assert_true(executable)
  // The tests run between the two.
  let block = scratch_block()
  assert_true(block.contains("\nslimfit check\n"), msg=block)
}

///|
async test "a new tool's gate fails naming a scratch directory its tests left, and passes when they leave none, whatever a run killed beside it left" {
  // The step is a shell script's, which Windows' runs do not hold.
  if @env.get_env_var("OS") is Some("Windows_NT") {
    return
  }
  with_tool_tree(async fn(dir) {
    @fs.mkdir("\{dir}/bin")
    @fs.mkdir("\{dir}/cache/demo-scratch", recursive=true)
    // A stand-in slimfit, its tests run: with LEAK set, one leaves its
    // directory, named as the tool's scratch package names one. As they
    // run, a test of another worktree's run is ended by SIGKILL, leaving
    // its own.
    write(
      dir,
      "bin/slimfit",
      (
        #|#!/bin/sh
        #|[ -z "$LEAK" ] || mkdir "$TIDE_CLI_SCRATCH/demo-$LEAK.$$.x"
        #|sh -c 'mkdir "$XDG_CACHE_HOME/demo-scratch/demo-beside.$$.x"; kill -KILL $$' || :
        #|
      ),
      executable=true,
    )
    let script = "set -eu\nexport XDG_CACHE_HOME=\"\{dir}/cache\"\nPATH=\"$PWD/bin:/usr/bin:/bin\"\n\{scratch_block()}"
    let (code, _, err) = sh(dir, "export LEAK=\n\{script}")
    assert_eq(code, 0, msg=err)
    // Gone by the sweep as the gate ends, and the gate's own with it.
    assert_eq(@fs.readdir("\{dir}/cache/demo-scratch"), [], msg=err)
    let (code, _, err) = sh(dir, "export LEAK=leak\n\{script}")
    assert_eq(code, 1, msg=err)
    let named = err
      .split("\n")
      .filter(line => line.has_prefix("\{dir}/cache/demo-scratch/"))
      .collect()
    assert_eq(named.length(), 1, msg=err)
    assert_true(named[0].contains("/demo-leak."), msg=err)
  })
}
