///|
/// A tree holding `scripts/scratch-left.sh` and a `scratch/scratch.mbt`
/// whose prefix is `prefix`, as a tool's: its path.
async fn scratch_tree(b : Bench, prefix : String) -> String {
  let tree = "\{b.root}/tool"
  @fs.mkdir("\{tree}/scripts", recursive=true)
  @fs.mkdir("\{tree}/scratch", recursive=true)
  @scratch.write_fixture(
    "\{tree}/scripts/scratch-left.sh",
    @fs.read_text("scripts/scratch-left.sh"),
    executable=true,
  )
  @fs.write_text(
    "\{tree}/scratch/scratch.mbt",
    "///|\npub let prefix : String = \"\{prefix}\"\n",
  )
  tree
}

///|
/// Where the bench's tool whose prefix is `prefix` makes its scratch
/// directories, made.
async fn scratch_base(b : Bench, prefix : String) -> String {
  let base = "\{b.root}/home/.cache/\{prefix}scratch"
  @fs.mkdir(base, recursive=true)
  base
}

///|
/// Directories in `base` that start with `prefix` as a
/// scratch directory does, but whose names state no maker: whose they are,
/// and whether they still run, nothing says.
fn unstated(base : String, prefix : String) -> Array[String] {
  ["unnamed", "state-Ab12Cd", "state.1a.b2", "state.a1"].map(name => {
    "\{base}/\{prefix}\{name}"
  })
}

///|
/// The directory `scratch-left.sh run` makes for a gate's own tests in the
/// bench's `tree`, the gate this process: as the gate holds it in its
/// environment.
async fn gate_run(b : Bench, tree : String) -> Map[String, String] {
  let ran = b.run("exec scripts/scratch-left.sh run", cwd=tree)
  assert_eq(ran.code, 0, msg=ran.err)
  { "TIDE_CLI_SCRATCH": ran.out.trim().to_owned() }
}

///|
async test "scratch-left.sh check fails naming each directory left in the gate's own whose maker ended, and none another run left" {
  guard Bench::new() is Some(b) else { return }
  defer @async.protect_from_cancel(() => b.remove())
  let prefix = "left-"
  let tree = scratch_tree(b, prefix)
  let base = scratch_base(b, prefix)
  let env = gate_run(b, tree)
  let own = env["TIDE_CLI_SCRATCH"]
  assert_true(own.has_prefix("\{base}/\{prefix}gate."), msg=own)
  // A maker that ended, and this test's own process, which runs.
  let ended = b.run("echo $$", cwd=tree).out.trim().to_owned()
  let running = b.run("echo $PPID", cwd=tree).out.trim().to_owned()
  // A run beside the gate, killed while the gate's tests run.
  let beside = "\{base}/\{prefix}beside.\{ended}.a1"
  let live = "\{own}/\{prefix}live.\{running}.b2"
  let unstated = unstated(own, prefix)
  for dir in [beside, live, ..unstated] {
    @fs.mkdir(dir)
  }
  let checked = b.run("scripts/scratch-left.sh check", cwd=tree, env~)
  assert_eq((checked.code, checked.err), (0, ""))
  let left = "\{own}/\{prefix}left.\{ended}.c3"
  @fs.mkdir(left)
  // Another gate's sweep leaves this one's directory, and what it holds,
  // and takes what the killed run left.
  let swept = b.run("scripts/scratch-left.sh sweep", cwd=tree)
  assert_eq(swept.code, 0, msg=swept.err)
  assert_true(!@fs.exists(beside))
  let checked = b.run("scripts/scratch-left.sh check", cwd=tree, env~)
  assert_eq(checked.code, 1, msg=checked.err)
  assert_true(checked.err.contains("@scratch.with_dir"), msg=checked.err)
  assert_true(checked.err.has_suffix(":\n\{left}\n"), msg=checked.err)
  // The gate's own sweep, as it ends, takes its directory whole.
  let swept = b.run("scripts/scratch-left.sh sweep \{own}", cwd=tree)
  assert_eq(swept.code, 0, msg=swept.err)
  assert_true(!@fs.exists(own))
}

///|
async test "scratch-left.sh check refuses a gate that gave its tests no directory of their own" {
  guard Bench::new() is Some(b) else { return }
  defer @async.protect_from_cancel(() => b.remove())
  let tree = scratch_tree(b, "left-")
  let ran = b.run("scripts/scratch-left.sh check", cwd=tree)
  assert_eq(ran.code, 2)
  assert_true(ran.err.contains("scratch-left.sh run"), msg=ran.err)
}

///|
async test "scratch-left.sh refuses a tree whose scratch.mbt names no prefix" {
  guard Bench::new() is Some(b) else { return }
  defer @async.protect_from_cancel(() => b.remove())
  let tree = scratch_tree(b, "")
  let ran = b.run("scripts/scratch-left.sh list", cwd=tree)
  assert_eq(ran.code, 1)
  assert_true(ran.err.contains("no prefix in scratch/scratch.mbt"), msg=ran.err)
}

///|
async test "scratch-left.sh sweep removes each directory whose maker ended, and leaves a running one's and one whose name states none" {
  guard Bench::new() is Some(b) else { return }
  defer @async.protect_from_cancel(() => b.remove())
  let prefix = "sweep-"
  let tree = scratch_tree(b, prefix)
  let base = scratch_base(b, prefix)
  let ended = b.run("echo $$", cwd=tree).out.trim().to_owned()
  let running = b.run("echo $PPID", cwd=tree).out.trim().to_owned()
  let left = "\{base}/\{prefix}left.\{ended}.a1"
  let live = "\{base}/\{prefix}live.\{running}.b2"
  let unstated = unstated(base, prefix)
  for dir in [left, live, ..unstated] {
    @fs.mkdir(dir)
  }
  @fs.write_text("\{left}/held", "a run's")
  let swept = b.run("scripts/scratch-left.sh sweep", cwd=tree)
  assert_eq((swept.code, swept.out), (0, ""), msg=swept.err)
  assert_true(swept.err.contains("\{left},"), msg=swept.err)
  let listed = b.run("scripts/scratch-left.sh list", cwd=tree)
  assert_eq(listed.out, "\{live}\n")
  assert_true(!@fs.exists(left))
  for dir in unstated {
    assert_true(@fs.exists(dir), msg="\{dir} is gone\n\{swept.err}")
  }
}

///|
async test "scratch-left.sh sweep takes every directory out of where they are made before it removes any, and the next sweep removes what one cut short left" {
  guard Bench::new() is Some(b) else { return }
  defer @async.protect_from_cancel(() => b.remove())
  let prefix = "aside-"
  let tree = scratch_tree(b, prefix)
  let base = scratch_base(b, prefix)
  let ended = b.run("echo $$", cwd=tree).out.trim().to_owned()
  let dirs = [
    "\{base}/\{prefix}a.\{ended}.a1",
    "\{base}/\{prefix}b.\{ended}.b2",
  ]
  for dir in dirs {
    @fs.mkdir(dir)
    @fs.write_text("\{dir}/held", "a run's")
  }
  // Ended by its limit's SIGKILL at its first removal, as a slow one is.
  b.program("rm", "#!/bin/sh\nkill -KILL $PPID\n")
  let cut = b.run("scripts/scratch-left.sh sweep", cwd=tree)
  assert_true(cut.code != 0, msg=cut.err)
  for dir in dirs {
    assert_true(!@fs.exists(dir), msg="\{dir} is still there\n\{cut.err}")
  }
  let aside = "\{tree}/_build/scratch-left"
  assert_true(@fs.exists(aside))
  b.program("rm", "#!/bin/sh\nexec /bin/rm \"$@\"\n")
  let next = b.run("scripts/scratch-left.sh sweep", cwd=tree)
  assert_eq(next.code, 0, msg=next.err)
  assert_true(!@fs.exists(aside))
}

///|
async test "scratch-left.sh sweep removes a directory left without permission to write or search it, moved aside or not, and changes nothing a symlink in it names" {
  guard Bench::new() is Some(b) else { return }
  defer @async.protect_from_cancel(() => b.remove())
  let prefix = "shut-"
  let tree = scratch_tree(b, prefix)
  let base = scratch_base(b, prefix)
  let ended = b.run("echo $$", cwd=tree).out.trim().to_owned()
  let aside = "\{tree}/_build/scratch-left"
  let outside = "\{b.root}/outside"
  @fs.mkdir(outside, permission=0o555)
  // The second time the scratch directory is on another file system, so
  // nothing is moved.
  for other_mount in [false, true] {
    if other_mount {
      b.program("df", "#!/bin/sh\necho \"$2\"\n")
    }
    // One shut below its top, one at its top, one an earlier sweep left.
    let left = [
      "\{base}/\{prefix}below.\{ended}.a1",
      "\{base}/\{prefix}top.\{ended}.b2",
      "\{aside}/\{prefix}earlier.\{ended}.c3",
    ]
    let made = b.run(
      (
        $|set -e
        $|for dir in \{left.join(" ")}; do
        $|    mkdir -p "$dir/data/Media" "$dir/none/held"
        $|    touch "$dir/data/Media/f"
        $|    ln -s "\{outside}" "$dir/data/link"
        $|    chmod 000 "$dir/none"
        $|    chmod 555 "$dir/data"
        $|done
        $|chmod 555 "\{left[1]}"
      ),
      cwd=tree,
    )
    assert_eq(made.code, 0, msg=made.err)
    let swept = b.run("scripts/scratch-left.sh sweep", cwd=tree)
    // Whatever the sweep left, the bench can remove.
    b.run("chmod -R u+rwx \{base} \{tree}", cwd=tree) |> ignore
    assert_eq(swept.code, 0, msg=swept.err)
    assert_true(!swept.err.contains("denied"), msg=swept.err)
    assert_true(!@fs.exists(aside), msg=swept.err)
    assert_eq(b.run("ls -A \{base}", cwd=tree).out, "")
    let mode = b.run("ls -ld \{outside}", cwd=tree).out
    assert_true(mode.has_prefix("dr-xr-xr-x"), msg=mode)
  }
}

///|
async test "scratch-left.sh does not count a directory its maker removed before ending, after the list saw it" {
  guard Bench::new() is Some(b) else { return }
  defer @async.protect_from_cancel(() => b.remove())
  let prefix = "left-"
  let tree = scratch_tree(b, prefix)
  let env = gate_run(b, tree)
  // A test still running when the list is taken.
  let maker = b.run("sleep 60 >/dev/null 2>&1 & echo $!", cwd=tree).out
    .trim()
    .to_owned()
  let dir = "\{env["TIDE_CLI_SCRATCH"]}/\{prefix}race.\{maker}.c3"
  defer @async.protect_from_cancel(() => {
    b.run("kill \{maker} 2>/dev/null", cwd=tree) |> ignore
  })
  @fs.mkdir(dir)
  // It removes its directory and ends right after the list sees it.
  b.program(
    "sort",
    (
      $|#!/bin/sh
      $|/usr/bin/sort "$@"
      $|rm -rf "\{dir}"
      $|kill \{maker}
      $|while kill -0 \{maker} 2>/dev/null; do sleep 0.05; done
      $|
    ),
  )
  let checked = b.run("scripts/scratch-left.sh check", cwd=tree, env~)
  assert_eq(checked.code, 0, msg=checked.err)
}
