// The tests `slow.sh` runs, the slow checks before landing, and no other:
// each marked `#skip`, so `moon test` and the gate's `slimfit check` pass
// them by, and `slow.sh` runs this file alone with `--include-skipped`.
// Each writes a tool and runs its gate whole (`tool_gate`), or follows a
// fix that writes two more. What `new`, `add` and `upgrade` write is
// asserted where every gate runs, by the tests of the same tool in
// `main_wbtest.mbt` and `upgrade_wbtest.mbt`; here, only that the tool's
// own tests pass as written. At every landing these were 94% of cmd/main's
// CPU (measured 2026-12-07 with /usr/bin/time, each test alone: 612s of
// 652s).

///|
/// What the tests that failed in the gate of the tool at `dir` said, its
/// assertions among it: from what slimfit keeps of `moon test`, whose
/// own answer only names them. Empty when none failed.
async fn failures(dir : String) -> String {
  let log = "\{dir}/.slimfit/out/moonbit/moon-test.txt"
  guard @fs.exists(log) else { return "" }
  let said = []
  let mut failed = false
  for line in @fs.read_text(log).split("\n") {
    // A failure is a line naming its test, then the rest of its message, up
    // to the next test's line or the count.
    if line.has_prefix("[") && line.contains("] test ") {
      failed = line.contains(" failed: ")
    } else if line.has_prefix("Total tests: ") {
      failed = false
    }
    if failed {
      said.push(line.to_owned())
    }
  }
  said.join("\n")
}

///|
/// The gate of the tool at `dir`, run whole: green, or its output and what
/// its failing tests said; not run on a host without the fits it runs
/// (`fits_here`).
async fn tool_gate(dir : String) -> Unit {
  if !fits_here() {
    println("not run: the gate of \{dir}, this host has no fits")
    return
  }
  let gate = @process.run(
    "\{dir}/gate.sh",
    [],
    cwd=dir,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  assert_eq(
    gate.exit_code,
    0,
    msg="\{gate.stdout_text()}\n\{gate.stderr_text()}\n\{failures(dir)}",
  )
  // Its time: the tool's gate from an empty _build.
  println(
    gate
    .stderr_text()
    .split("\n")
    .filter(l => l.has_prefix("gate: green"))
    .collect()
    .join(""),
  )
}

///|
/// A tool `name` under `root` as `tide-cli new` sets it up, its repository
/// and the fits' records with it, which its gate needs; then given each of
/// `capabilities` by `tide-cli add`, in order. Its directory.
async fn made(
  root : String,
  name~ : String = "x",
  capabilities~ : Array[String] = [],
) -> String {
  let dir = "\{root}/\{name}"
  let (code, out, _) = tide_cli([
    "new", name, "--dir", dir, "--description", "Keeps an agent's plans between its sessions",
  ])
  assert_eq(code, 0, msg=out)
  for capability in capabilities {
    let (code, out, _) = tide_cli(["add", capability, "--dir", dir])
    assert_eq(code, 0, msg="add \{capability}: \{out}")
  }
  dir
}

///|
#skip("slow.sh runs it")
async test "a tool tide-cli new sets up has its gate green as written" {
  @scratch.with_dir("new", async fn(root) {
    tool_gate(made(root, name="plans"))
  })
}

///|
#skip("slow.sh runs it")
async test "a tool of an older skeleton upgraded has its gate green" {
  @scratch.with_dir("new", async fn(root) {
    let dir = made(root, name="plans")
    older(dir)
    let (code, out, _) = tide_cli(["upgrade", "--dir", dir])
    assert_eq(code, 0, msg=out)
    tool_gate(dir)
  })
}

///|
#skip("slow.sh runs it")
async test "a new tool given db has its gate green: the store's tests, and the binary's" {
  @scratch.with_dir("new", async fn(root) {
    tool_gate(made(root, capabilities=["db"]))
  })
}

///|
#skip("slow.sh runs it")
async test "a new tool given serve has its gate green: the runtime's tests, and the binary's, which start its server and stop it" {
  @scratch.with_dir("new", async fn(root) {
    tool_gate(made(root, capabilities=["serve"]))
  })
}

///|
#skip("slow.sh runs it")
async test "a new tool given stream has its gate green, and with db and serve too: each stream run through --server as it runs here" {
  @scratch.with_dir("new", async fn(root) {
    // The runtime's tests, and the binary's: `count` streams its lines.
    let dir = made(root, capabilities=["stream"])
    tool_gate(dir)
    // With a store and a server, `changes --follow` streams too.
    for capability in ["db", "serve"] {
      let (code, out, _) = tide_cli(["add", capability, "--dir", dir])
      assert_eq(code, 0, msg=out)
    }
    tool_gate(dir)
  })
}

///|
#skip("slow.sh runs it")
async test "a new tool given db and jobs has its gate green: a runner killed mid-job finished by the next from what the store holds" {
  @scratch.with_dir("new", async fn(root) {
    // The runtime's tests, and the binary's: a job answered at once, its
    // runner finishing it, followed to its answer, and a runner killed
    // mid-job finished by the next from what the store holds.
    tool_gate(made(root, capabilities=["db", "jobs"]))
  })
}

///|
/// The clusters' directories under the temp directory, each
/// `x-pg.<pid>.<n>`, the scratch directory of a test of the tool `x`, by
/// name; none where `base` is not made yet.
async fn clusters(base : String) -> Array[String] {
  guard @fs.exists(base) else { return [] }
  @fs.readdir(base, include_hidden=true).filter(name => name.has_prefix("x-pg."))
}

///|
/// Whether the process `pid` is running.
async fn alive(pid : String) -> Bool {
  @process.run("kill", ["-0", pid], stderr=Discard, accepted_exit_code=_ => true).exit_code ==
  0
}

///|
#skip("slow.sh runs it")
async test "a new tool given postgres has its gate green; each test on a cluster of its own removed after" {
  @scratch.with_dir("new", async fn(root) {
    let dir = made(root, capabilities=["postgres"])
    // The runtime's tests and the binary's each start a cluster of their own:
    // none is left once its process ends, which x's gate checks in the
    // directory it gives them, and this in what holds that.
    // Where `x` makes its own: beside tide-cli's, whose directory holds
    // root; on Windows the temp directory both are in, named with `\`.
    let slash = root.rev_find("/").unwrap_or(-1)
    let backslash = root.rev_find("\\").unwrap_or(-1)
    let cut = if slash > backslash { slash } else { backslash }
    let base = root[:cut + 1]
      .to_owned()
      .replace(old="/\{@scratch.prefix}scratch/", new="/x-scratch/")
    let before = clusters(base)
    tool_gate(dir)
    assert_true(@fs.exists(base), msg="\{base}: x's tests made none there")
    for name in clusters(base) {
      let pid = name
        .split(".")
        .drop(1)
        .next()
        .map(p => p.to_owned())
        .unwrap_or("")
      assert_true(
        before.contains(name) || alive(pid),
        msg="\{base}\{name} left by \{pid}",
      )
    }
  })
}

///|
#skip("slow.sh runs it")
async test "a new tool given db, serve and session has its gate green: a refresh token used twice refused, a revoke refused on a second server" {
  @scratch.with_dir("new", async fn(root) {
    // The runtime's tests, and the binary's: a refresh token used twice
    // refused and its pair after; a revoke refusing a token in its time on a
    // second server sharing the store; a rotated key; no token in plaintext.
    tool_gate(made(root, capabilities=["db", "serve", "session"]))
  })
}

///|
#skip("slow.sh runs it")
async test "a new tool given db, serve and operators has its gate green: a caller below a command's role refused and audited" {
  @scratch.with_dir("new", async fn(root) {
    // The runtime's tests, and the binary's: a caller below a command's role
    // refused role_needed and audited; an update or delete of the audit
    // refused by the store; an irreversible command answering its plan and
    // changing nothing, refused with a plan used or changed, run once with
    // its plan; a contact masked unless an admin reveals it.
    tool_gate(made(root, capabilities=["db", "serve", "operators"]))
  })
}

///|
#skip("slow.sh runs it")
async test "a new tool given db, serve, session, operators and support has its gate green: a reply lands in the user's inbox and queues its push once" {
  @scratch.with_dir("new", async fn(root) {
    // The runtime's tests, and the binary's: feedback opening a ticket; a
    // reply confirmed landing in the user's inbox, read the same from two
    // sessions, its push queued once; a reply rolled back queuing none; a
    // ticket closed refusing a new reply; a screenshot over the core's limit
    // refused before it is read.
    tool_gate(
      made(root, capabilities=["db", "serve", "session", "operators", "support"]),
    )
  })
}

///|
#skip("slow.sh runs it")
async test "a new tool given converge has its gate green: apply reaches the same end from every start, and killed after any action is finished by the next" {
  @scratch.with_dir("new", async fn(root) {
    // The runtime's proofs and tests, and the example's: every combination of
    // its conditions, a kill after each action, a check and a dry run that
    // write nothing; and the binary's: each end's exit code, a wait ended by
    // the person's part, an undo run as written.
    tool_gate(made(root, capabilities=["converge"]))
  })
}

///|
#skip("slow.sh runs it")
async test "the fix of an entry add left to integrate, followed, compiles, and add --strict then needs nothing more" {
  @scratch.with_dir("new", async fn(root) {
    let dir = taken_over(root)
    let fix = integration_fix(answered(["add", "jobs", "--dir", dir]))
    // The fix followed: both skeletons written, their change made by patch.
    let dirs = [("<before>", "\{root}/before"), ("<after>", "\{root}/after")]
    for command in commands_of(fix, dirs) {
      let (code, out, _) = tide_cli(command)
      assert_eq(code, 0, msg=out)
    }
    let path = "cmd/main/main.mbt"
    @fs.write_text("\{root}/was", body_at("\{root}/before/\{path}"))
    @fs.write_text("\{root}/will", body_at("\{root}/after/\{path}"))
    let diff = @process.run(
      "diff",
      ["-u", "\{root}/was", "\{root}/will"],
      stdout=Collect,
      accepted_exit_code=_ => true,
    )
    @fs.write_text("\{root}/change.diff", diff.stdout_text())
    @process.run("patch", ["-s", "\{dir}/\{path}", "\{root}/change.diff"])
    |> ignore
    let (code, said) = checked(dir)
    assert_eq(code, 0, msg=said)
    // Integrated: --strict goes on, leaving it as needing nothing more.
    let again = answered(["add", "jobs", "--dir", dir, "--strict"])
    assert_eq(listed(again, "written"), [])
  })
}
