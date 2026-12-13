///|
/// A stand-in of a test executable moon runs, at the path and with the
/// arguments moon gives one: it writes its pid to `pid`, then waits on a
/// child that does not end, as a test waiting on a program it started does.
let hung_test : String =
  #|#!/bin/sh
  #|echo $$ > "$(dirname "$0")/pid"
  #|sleep 600

///|
async test "bound.sh ends a command past its bound, red, naming the test executable still running and what it waits on, and leaves none of it running" {
  guard Bench::new() is Some(b) else { return }
  defer @async.protect_from_cancel(() => remove_scratch(b.root))
  let dir = "\{b.root}/_build/native/debug/test/jobs"
  @fs.mkdir(dir, recursive=true)
  @fs.write_text("\{dir}/jobs.whitebox_test.exe", hung_test, permission=0o755)
  let started = @async.now()
  let ran = b.run(
    "exec \"$BOUND\" 2 sh -c '\"$0\" jobs_wbtest.mbt:0-6; echo after' \"\{dir}/jobs.whitebox_test.exe\"",
    cwd=b.root,
    env={ "BOUND": @fs.realpath("scripts/bound.sh") },
  )
  let took = @async.now() - started
  assert_eq(ran.code, 124, msg=ran.err)
  assert_true(took < 15_000L, msg="took \{took} ms")
  assert_eq(ran.out, "")
  assert_true(ran.err.contains("passed its bound of 2 s"), msg=ran.err)
  assert_true(
    ran.err.contains("still running: the tests of jobs in jobs_wbtest.mbt:0-6"),
    msg=ran.err,
  )
  assert_true(ran.err.contains("sleep 600"), msg=ran.err)
  // Ended, with the child it waited on.
  let pid = @fs.read_text("\{dir}/pid").trim().to_owned()
  let alive = @process.run("kill", ["-0", pid], stderr=Discard, accepted_exit_code=_ => {
    true
  })
  assert_true(alive.exit_code != 0, msg="pid \{pid} still runs")
}

///|
async test "bound.sh passes on a command that ends within its bound: its exit code and output, its stdin /dev/null whatever the gate's" {
  guard Bench::new() is Some(b) else { return }
  defer @async.protect_from_cancel(() => remove_scratch(b.root))
  // The gate's stdin a pipe nothing writes to and nothing closes, as a
  // terminal is: `cat` reading it would wait until the bound.
  let ran = b.run(
    "mkfifo in && exec 3<>in && \"$BOUND\" 30 sh -c 'cat; echo read to its end; exit 3' <&3",
    cwd=b.root,
    env={ "BOUND": @fs.realpath("scripts/bound.sh") },
  )
  assert_eq((ran.code, ran.out, ran.err), (3, "read to its end\n", ""))
}
