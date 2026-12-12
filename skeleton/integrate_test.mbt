///|
/// The tool `plans` as `new` writes it, with `own` taken over: its header
/// deleted and its body rewritten by `edit`.
fn taken_over(own : String, edit : (String) -> String) -> Map[String, String] {
  let files : Map[String, String] = Map([])
  for file in @skeleton.files("plans") {
    files[file.0] = file.1
  }
  files[own] = edit(@skeleton.unheaded(own, files[own]).unwrap().1)
  files
}

///|
/// The body of `path` as the skeleton writes it for `plans` with `chosen`.
fn skeleton_body(path : String, chosen : Array[String]) -> String raise {
  guard @skeleton.files("plans", chosen~).iter().find_first(f => f.0 == path)
    is Some(file) else {
    fail("the skeleton writes no \{path}")
  }
  @skeleton.unheaded(path, file.1).unwrap().1
}

///|
/// What `add` plans: each file it writes, and each it leaves with whether it
/// needs integrating.
fn added(
  files : Map[String, String],
  capability : String,
  strict~ : Bool = false,
) -> Result[(Array[String], Array[(String, Bool)]), Array[String]] {
  match @skeleton.add(files, capability, dir="plans", strict~) {
    Ok(plan) =>
      Ok(
        (
          plan.written.map(w => w.path),
          plan.left.map(l => (l.path, l.integrate)),
        ),
      )
    Err(faults) => Err(faults.map(f => @help.Table::code(f.code)))
  }
}

///|
test "add marks a file the tool took over that the capability changes as needing integration, and --strict refuses it, writing nothing" {
  let files = taken_over("cmd/main/main.mbt", body => body)
  guard added(files, "jobs") is Ok((written, left)) else { fail("refused") }
  assert_eq(left, [("cmd/main/main.mbt", true)])
  // The rest is written as without --strict: the record last.
  assert_eq(written.last(), Some(@skeleton.record_path))
  guard @skeleton.add(files, "jobs", dir="plans") is Ok(plan) else {
    fail("refused")
  }
  let fix = plan.left[0].fix
  // How to see the change, never deleting the tool's own file.
  assert_true(!fix.contains("delete"), msg=fix)
  assert_true(
    fix.contains(
      "`tide-cli new plans --dir <before>`; and `tide-cli new plans --dir <after>`, then `tide-cli add db --dir <after>`, then `tide-cli add stream --dir <after>`, then `tide-cli add jobs --dir <after>`",
    ),
    msg=fix,
  )
  assert_true(
    fix.contains("`diff <before>/cmd/main/main.mbt <after>/cmd/main/main.mbt`"),
    msg=fix,
  )
  assert_true(fix.contains("`moon check --deny-warn --target native`"), msg=fix)
  // --strict refuses, one fault per such file, so nothing is written.
  guard @skeleton.add(files, "jobs", dir="plans", strict=true) is Err([fault]) else {
    fail("not refused")
  }
  assert_eq(@help.Table::code(fault.code), "needs_integration")
  assert_true(fault.message.contains("`plans/cmd/main/main.mbt`"))
  assert_true(fault.fix.has_prefix(fix), msg=fault.fix)
}

///|
test "add needs no integration of a file the tool took over that the capability leaves as it was, and --strict goes on" {
  let files = taken_over("help/help.mbt", body => body + "\n///|\nlet own = 1\n")
  for strict in [false, true] {
    guard added(files, "jobs", strict~) is Ok((written, left)) else {
      fail("refused")
    }
    assert_eq(left, [("help/help.mbt", false)])
    assert_true(written.contains("jobs/jobs.mbt"))
  }
}

///|
test "add needs no integration of a taken-over file that holds the capability's change already" {
  // The tool's own main.mbt: the skeleton's with jobs, and a block more.
  let files = taken_over("cmd/main/main.mbt", _ => {
    skeleton_body("cmd/main/main.mbt", ["db", "stream", "jobs"]) catch {
      _ => ""
    }
  })
  files["cmd/main/main.mbt"] = files["cmd/main/main.mbt"] +
    "\n///|\nlet own = 1\n"
  guard added(files, "jobs", strict=true) is Ok((_, left)) else {
    fail("refused")
  }
  assert_eq(left, [("cmd/main/main.mbt", false)])
  // A line the change takes away, kept, still needs it.
  files["cmd/main/main.mbt"] = files["cmd/main/main.mbt"] + "fn main {\n"
  assert_true(skeleton_body("cmd/main/main.mbt", []).contains("\nfn main {\n"))
  assert_eq(added(files, "jobs", strict=true), Err(["needs_integration"]))
}

///|
test "add with every header whole leaves nothing, and run again needs no integration" {
  let files = taken_over("cmd/main/main.mbt", body => body)
  files["cmd/main/main.mbt"] = @skeleton.files("plans")
    .iter()
    .find_first(f => f.0 == "cmd/main/main.mbt")
    .unwrap().1
  guard @skeleton.add(files, "jobs", dir="plans", strict=true) is Ok(plan) else {
    fail("refused")
  }
  assert_eq(plan.left, [])
  // Taken over after jobs was added: add again changes nothing it holds.
  for w in plan.written {
    files[w.path] = w.text
  }
  files["cmd/main/main.mbt"] = skeleton_body("cmd/main/main.mbt", [
    "db", "stream", "jobs",
  ])
  assert_eq(
    added(files, "jobs", strict=true),
    Ok(([], [("cmd/main/main.mbt", false)])),
  )
}

///|
test "upgrade compares a file it leaves with the skeleton's and never says to delete it" {
  let files = taken_over("core/core.mbt", body => body + "\n///|\nlet own = 1\n")
  guard @skeleton.upgrade(files, dir="plans") is Ok(plan) else {
    fail("refused")
  }
  guard plan.left is [left] else { fail("left \{plan.left.length()}") }
  assert_eq(left.integrate, false)
  assert_eq(
    left.fix,
    "it stays the tool's own; to compare it with the skeleton's, running `tide-cli new plans --dir <scratch>` writes it at `<scratch>/core/core.mbt`",
  )
}
