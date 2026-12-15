///|
/// The skeleton's gate.sh from its list of the scratch directories to its
/// check of them after the tests.
fn scratch_block() -> String raise {
  let gate = @skeleton.files("demo")
    .iter()
    .find_first(f => f.0 == "gate.sh")
    .map(f => f.1)
    .unwrap_or("")
  let last = "\nscripts/scratch-left.sh check \"$scratch_before\"\n"
  guard gate.find("scratch_before=") is Some(start) &&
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
  assert_true(body("scratch/scratch_test.mbt").contains("@scratch.with_dir"))
  assert_true(body("scratch/moon.pkg").contains("moonbitlang/core/async/fs"))
  assert_true(body("scripts/scratch-left.sh").has_prefix("#!/bin/sh\n"))
  guard files.iter().find_first(f => f.0 == "scripts/scratch-left.sh")
    is Some((_, _, executable)) else {
    fail("no scripts/scratch-left.sh")
  }
  assert_true(executable)
  // The tests run between the list and the check.
  let block = scratch_block()
  assert_true(block.contains("\nslimfit check\n"), msg=block)
}

///|
async test "a new tool's gate fails naming a scratch directory its tests left, and passes when they leave none" {
  // The step is a shell script's on /tmp, which Windows' runs do not hold.
  if @env.get_env_var("OS") is Some("Windows_NT") {
    return
  }
  with_tool_tree(async fn(dir) {
    @fs.mkdir("\{dir}/bin")
    // A prefix of this run's own, none another's begins: a gate beside this
    // one, sweeping `demo-*`, removes nothing of it.
    let prefix = "leak-\{dir.split(".").last().unwrap_or("")}-"
    let scratch = @fs.read_text("\{dir}/scratch/scratch.mbt")
    write(
      dir,
      "scratch/scratch.mbt",
      scratch.replace(old="\"demo-\"", new="\"\{prefix}\""),
    )
    // A stand-in slimfit, its tests run: with LEAK set, one leaves its
    // directory, named as the tool's scratch package names one.
    write(
      dir,
      "bin/slimfit",
      "#!/bin/sh\n[ -z \"$LEAK\" ] || mkdir \"/tmp/\{prefix}$LEAK.$$.x\"\n",
      executable=true,
    )
    let script = "set -eu\nPATH=\"$PWD/bin:/usr/bin:/bin\"\n\{scratch_block()}"
    let (code, _, err) = sh(dir, "export LEAK=\n\{script}")
    assert_eq((code, err), (0, ""))
    let (code, _, err) = sh(dir, "export LEAK=leak\n\{script}")
    assert_eq(code, 1, msg=err)
    assert_true(err.contains("\n/tmp/\{prefix}leak."), msg=err)
  })
}
