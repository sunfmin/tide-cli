///|
async test "tests leave executable writes to @scratch.write_fixture" {
  // Not `git grep`: the mutants run in a copy that is no repository.
  let ran = @process.run(
    "grep",
    [
      "-rnE", "permission.*0o7[0-7]{2}", ".", "--include=*test.mbt", "--include=bench.mbt",
      "--include=fixture.mbt", "--exclude-dir=_build", "--exclude-dir=.mooncakes",
      "--exclude-dir=.slimfit",
    ],
    stdout=Collect,
    accepted_exit_code=code => code == 0 || code == 1,
  )
  assert_eq(ran.stdout_text(), "")
}

///|
async test "a bench replaces a program and runs the new script exactly as written" {
  guard Bench::new() is Some(b) else { return }
  defer @async.protect_from_cancel(() => b.remove())
  let name = "a 'quoted' program"
  b.program(name, "#!/bin/sh\nexit 1\n")
  let script = "#!/bin/sh\nprintf '%s' \"$1\""
  b.program(name, script)
  assert_eq(@fs.read_text("\{b.root}/bin/\{name}"), script)
  let ran = b.run("exec \"$PROGRAM\" ok", cwd=b.root, env={ "PROGRAM": name })
  assert_eq((ran.code, ran.out), (0, "ok"), msg=ran.err)
}

///|
async test "a plain fixture stays non-executable even with a shebang" {
  guard Bench::new() is Some(b) else { return }
  defer @async.protect_from_cancel(() => b.remove())
  let script = "#!/bin/sh\nexit 0\n"
  @scratch.write_fixture("\{b.root}/plain", script, executable=false)
  assert_eq(@fs.read_text("\{b.root}/plain"), script)
  assert_eq(b.run("test ! -x plain", cwd=b.root).code, 0)
}
