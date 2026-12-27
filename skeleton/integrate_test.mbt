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
  // core/request.mbt is generated from the tool's own manual, never the
  // skeleton's: left, needing no integration.
  assert_eq(left, [("cmd/main/main.mbt", true), ("core/request.mbt", false)])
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
  assert_eq(left, [("cmd/main/main.mbt", false), ("core/request.mbt", false)])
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

///|
/// The tool `x` that `new` writes, with `chosen` added in order.
fn tool_with(chosen : Array[String]) -> Map[String, String] raise {
  let files : Map[String, String] = Map([])
  for file in @skeleton.files("x") {
    files[file.0] = file.1
  }
  for c in chosen {
    guard @skeleton.add(files, c, dir="x") is Ok(plan) else {
      fail("\{c} refused after \{chosen.join(",")}")
    }
    for w in plan.written {
      files[w.path] = w.text
    }
  }
  files
}

///|
/// The capabilities each `tide-cli add <c>` of `fix` names, in order.
fn adds_of(fix : String) -> Array[String] {
  fix
  .split("`")
  .filter_map(part => {
    part
    .strip_prefix("tide-cli add ")
    .map(c => c.split(" ").next().unwrap_or("").to_owned())
  })
  .collect()
}

///|
test "a refusal of add names only commands that add the capability: on a tool's other store, in a new tool" {
  let capabilities = [
    "db", "postgres", "serve", "stream", "jobs", "session", "operators", "support",
  ]
  for
    has in [
      [],
      ["db"],
      ["postgres"],
      ["serve"],
      ["db", "serve"],
      ["postgres", "serve"],
      ["db", "serve", "session"],
    ] {
    let files = tool_with(has)
    for capability in capabilities {
      guard @skeleton.add(files, capability, dir="x") is Err(faults) else {
        continue
      }
      guard faults is [fault] else { fail("\{faults.length()} faults") }
      let code = @help.Table::code(fault.code)
      let adds = adds_of(fault.fix)
      // Followed, the fix adds the capability: in the tool itself when it
      // lacks what it needs, in a new tool when it keeps the other store.
      let (base, again) = match code {
        "needs_capability" => (has, adds)
        "one_store" => ([], adds)
        _ => fail("\{capability} on \{has.join(",")}: \{code}")
      }
      let done = tool_with(base)
      for c in again {
        guard @skeleton.add(done, c, dir="x") is Ok(plan) else {
          fail(
            "\{capability} on \{has.join(",")}: its fix's `add \{c}` is refused",
          )
        }
        for w in plan.written {
          done[w.path] = w.text
        }
      }
      if code == "needs_capability" {
        guard @skeleton.add(done, capability, dir="x") is Ok(plan) else {
          fail("\{capability} on \{has.join(",")}: refused after its fix")
        }
        for w in plan.written {
          done[w.path] = w.text
        }
      }
      assert_true(
        @skeleton.chosen(done).contains(capability),
        msg="\{capability} on \{has.join(",")}: \{fault.fix}",
      )
      // A tool on one store is never told to add the other.
      // Each command runs as written once its placeholders are filled: a
      // new tool named, every command in its directory, outside the tool.
      if code == "one_store" {
        assert_true(
          fault.fix.contains("`tide-cli new <name> --dir <dir>`"),
          msg=fault.fix,
        )
        assert_eq(
          fault.fix
          .split("`")
          .filter(p => p.has_prefix("tide-cli add "))
          .all(p => p.has_suffix(" --dir <dir>")),
          true,
          msg=fault.fix,
        )
      }
    }
  }
}

///|
test "add session, operators or support on postgres says a tool has one store and names no `add db` for it" {
  let files = tool_with(["postgres", "serve"])
  for capability in ["session", "operators", "support"] {
    guard @skeleton.add(files, capability, dir="x") is Err([fault]) else {
      fail("\{capability} not refused")
    }
    let needs = (if capability == "support" {
        ["db", "serve", "session", "operators", "support"]
      } else {
        ["db", "serve", capability]
      })
      .map(c => ", then `tide-cli add \{c} --dir <dir>`")
      .join("")
    assert_eq(ToJson::to_json(fault), {
      "code": "one_store",
      "message": "`x` keeps its data in `postgres`; `add \{capability}` needs `db`, which it would have to add, and a tool has one store",
      "fix": "keep `x` as it is, on `postgres` without `\{capability}`; or make a new tool for it in a directory outside this repository, `<dir>`, named `<name>`: run `tide-cli new <name> --dir <dir>`\{needs}",
    })
  }
}

///|
test "upgrade tells a file edited under its whole header how to make it the tool's own or take the skeleton's back" {
  let files : Map[String, String] = Map([])
  for file in @skeleton.files("plans") {
    files[file.0] = file.1
  }
  files["core/core.mbt"] = files["core/core.mbt"] + "\n///|\nlet own = 1\n"
  guard @skeleton.upgrade(files, dir="plans") is Ok(plan) else {
    fail("refused")
  }
  guard plan.left is [left] else { fail("left \{plan.left.length()}") }
  assert_eq(left.integrate, false)
  assert_eq(
    left.fix,
    "make it the tool's own by deleting its header line, which keeps your edits, or, once nothing of yours in it would be lost, take the skeleton's back: running `tide-cli new plans --dir <scratch>` writes it at `<scratch>/core/core.mbt`, headed `\{@skeleton.files("plans").filter(f => f.0 == "core/core.mbt")[0].1.split("\n").next().unwrap()}`, which you copy over it",
  )
}

///|
test "where_written says a base file is written with no capability only when no record holds the tool's" {
  let caveat = " as it is with no capability, since no \{@skeleton.record_path} records those the tool chose"
  let unrecorded = @skeleton.where_written(
    "plans",
    "core/core.mbt",
    recorded=None,
  )
  assert_true(unrecorded.has_suffix(caveat), msg=unrecorded)
  let recorded = @skeleton.where_written(
    "plans",
    "core/core.mbt",
    recorded=Some([]),
  )
  assert_true(!recorded.contains(caveat), msg=recorded)
  assert_eq(unrecorded, recorded + caveat)
}

///|
/// `text`, the file at `path`, headed as an older tide-cli headed it:
/// `generated by tide-cli, do not edit`, the same version and hash.
fn old_headed(path : String, text : String) -> String {
  guard @skeleton.unheaded(path, text) is Some((header, _)) else { return text }
  let comment = if text.contains("\n// \{@skeleton.mark}") ||
    text.has_prefix("// \{@skeleton.mark}") {
    "//"
  } else {
    "#"
  }
  let line = text
    .split("\n")
    .find_first(l => l.has_prefix("\{comment} \{@skeleton.mark}"))
    .unwrap()
    .to_owned()
  let digits = header.hash.to_string(radix=16)
  let hash = "0".repeat(16 - digits.length()) + digits
  text.replace(
    old=line,
    new="\{comment} generated by tide-cli, do not edit: skeleton \{header.version}, \{hash}",
  )
}

///|
test "upgrade rewrites a file under the old header whose hash holds, and leaves one edited under it" {
  let files : Map[String, String] = Map([])
  for file in @skeleton.files("plans") {
    files[file.0] = old_headed(file.0, file.1)
  }
  files["core/core.mbt"] = files["core/core.mbt"] + "\n///|\nlet own = 1\n"
  guard @skeleton.upgrade(files, dir="plans") is Ok(plan) else {
    fail("refused")
  }
  let fresh : Map[String, String] = Map([])
  for file in @skeleton.files("plans") {
    fresh[file.0] = file.1
  }
  let headed = fresh
    .iter()
    .filter(f => {
      @skeleton.unheaded(f.0, f.1) is Some(_) && f.0 != "core/core.mbt"
    })
    .map(f => f.0)
    .collect()
  headed.sort()
  let written = plan.written.map(w => w.path)
  written.sort()
  assert_eq(written, headed)
  for w in plan.written {
    assert_eq(w.text, fresh[w.path], msg=w.path)
  }
  guard plan.left is [left] else { fail("left \{plan.left.length()}") }
  assert_eq(left.path, "core/core.mbt")
}

///|
test "upgrade leaves core/request.mbt beside a cmd/main/main.mbt the tool keeps, naming the command that writes it from the manual" {
  let files = taken_over("cmd/main/main.mbt", body => body)
  // A tool whose `Request` is written by hand has no core/request.mbt.
  files.remove("core/request.mbt")
  guard @skeleton.upgrade(files, dir="plans") is Ok(plan) else {
    fail("refused")
  }
  assert_true(!plan.written.iter().any(w => w.path == "core/request.mbt"))
  guard plan.left.iter().find_first(l => l.path == "core/request.mbt")
    is Some(left) else {
    fail("not left")
  }
  assert_true(!left.integrate)
  assert_true(
    left.fix.contains(
      "`PLANS_REQUEST=write moon test --target native -p plans/cmd/main`",
    ),
    msg=left.fix,
  )
  // Beside the skeleton's own manual, it is written.
  let fresh : Map[String, String] = Map([])
  for file in @skeleton.files("plans") {
    fresh[file.0] = file.1
  }
  fresh.remove("core/request.mbt")
  guard @skeleton.upgrade(fresh, dir="plans") is Ok(plan) else {
    fail("refused")
  }
  assert_true(plan.written.iter().any(w => w.path == "core/request.mbt"))
}

///|
test "add writes the skeleton's core/request.mbt beside a manual the tool keeps while its own is the skeleton's, so the core it writes compiles" {
  // core/core.mbt, written with jobs, names `Tick`: the `Request` beside it
  // must declare it before the manual is integrated, or nothing compiles,
  // the test that writes it from the manual neither.
  let files = taken_over("cmd/main/main.mbt", body => body)
  guard @skeleton.add(files, "jobs", dir="plans") is Ok(plan) else {
    fail("refused")
  }
  guard plan.written.iter().find_first(w => w.path == "core/request.mbt")
    is Some(request) else {
    fail("not written")
  }
  let jobs = @skeleton.files("plans", chosen=["db", "stream", "jobs"])
  assert_eq(
    Some(request.text),
    jobs.iter().find_first(f => f.0 == "core/request.mbt").map(f => f.1),
  )
  // Still left: the manual's own once it is integrated.
  guard plan.left.iter().find_first(l => l.path == "core/request.mbt")
    is Some(left) else {
    fail("not left")
  }
  assert_true(
    left.fix.contains(
      "`PLANS_REQUEST=write moon test --target native -p plans/cmd/main`",
    ),
    msg=left.fix,
  )
  // One the tool wrote from a manual of its own is its own: left unwritten.
  files["core/request.mbt"] = files["core/request.mbt"] +
    "\n///|\nlet own = 1\n"
  guard @skeleton.add(files, "jobs", dir="plans") is Ok(plan) else {
    fail("refused")
  }
  assert_true(!plan.written.iter().any(w => w.path == "core/request.mbt"))
}

///|
/// `body`, a `core/request.mbt` as the skeleton writes it, generated from a
/// manual with a command of its own, `greet`, as the tool writes it: no
/// header.
fn greeting(body : String) -> String {
  body
  .replace(
    old="  Doctor\n",
    new="  Doctor\n  /// `greet`, as `--help` says.\n  Greet\n",
  )
  .replace(
    old="    Doctor => @help.tagged(\"doctor\", [])\n",
    new="    Doctor => @help.tagged(\"doctor\", [])\n    Greet => @help.tagged(\"greet\", [])\n",
  )
  .replace(
    old="    (\"doctor\", None) => Doctor\n",
    new="    (\"doctor\", None) => Doctor\n    (\"greet\", None) => Greet\n",
  )
}

///|
test "add marks core/request.mbt from a manual with a command of its own as needing integration: its change carried in by the diff, then written from the manual" {
  // core/core.mbt, written with jobs, names `Tick`: the tool's `Request`
  // must declare it before the manual is integrated, or nothing compiles,
  // the test that writes it from the manual neither. As the manual writes
  // it, unheaded; and headed, its hash holding, which add would write over.
  let own = greeting(skeleton_body("core/request.mbt", []))
  for request in [own, @skeleton.headed("core/request.mbt", own)] {
    let files = taken_over("cmd/main/main.mbt", body => body)
    files["core/request.mbt"] = request
    guard @skeleton.add(files, "jobs", dir="plans") is Ok(plan) else {
      fail("refused")
    }
    assert_true(!plan.written.iter().any(w => w.path == "core/request.mbt"))
    let left = plan.left.map(l => (l.path, l.integrate))
    left.sort()
    assert_eq(left, [("core/request.mbt", true), ("cmd/main/main.mbt", true)])
    guard plan.left.iter().find_first(l => l.path == "core/request.mbt")
      is Some({ fix, .. }) else {
      fail("not left")
    }
    // The change seen by the diff of the skeleton's two, made without a
    // compile; then the file written from the manual, which checks it.
    assert_true(
      fix.contains(
        "`tide-cli new plans --dir <before>`; and `tide-cli new plans --dir <after>`, then `tide-cli add db --dir <after>`, then `tide-cli add stream --dir <after>`, then `tide-cli add jobs --dir <after>`; `diff <before>/core/request.mbt <after>/core/request.mbt` shows the change; make it in `core/request.mbt`, then once `cmd/main/main.mbt` holds what it should, run `PLANS_REQUEST=write moon test --target native -p plans/cmd/main`, which writes it from the tool's manual, then run `moon check --deny-warn --target native`. The ringmaster director runs `./gate.sh` once and pushes the default branch when green",
      ),
      msg=fix,
    )
    assert_true(!fix.contains("delete"), msg=fix)
    // --strict refuses it beside the manual.
    assert_eq(
      added(files, "jobs", strict=true),
      Err(["needs_integration", "needs_integration"]),
    )
  }
  // Carried in, it needs integrating no more: unheaded, and headed, its
  // hash holding.
  let carried = greeting(
    skeleton_body("core/request.mbt", ["db", "stream", "jobs"]),
  )
  for request in [carried, @skeleton.headed("core/request.mbt", carried)] {
    let files = taken_over("cmd/main/main.mbt", body => body)
    files["core/request.mbt"] = request
    guard added(files, "jobs") is Ok((written, left)) else { fail("refused") }
    assert_true(!written.contains("core/request.mbt"))
    left.sort()
    assert_eq(left, [("core/request.mbt", false), ("cmd/main/main.mbt", true)])
  }
}

///|
/// Given a tool keeps its own version of a package and has none of the tests that came with the original
/// When its maintainer brings the rest of the tool up to date
/// Then no test of the original is put beside their version, and they are told which and why
test "upgrade leaves out a missing test of a file the tool keeps, saying why, and writes it beside the skeleton's own" {
  // Every such pair, a capability's among them: a tool has one store.
  for
    chosen in [
      ["db", "serve", "stream", "jobs", "session", "operators", "support"],
      ["postgres"],
    ] {
    let fresh : Map[String, String] = Map([])
    for file in @skeleton.files("plans", chosen~) {
      fresh[file.0] = file.1
    }
    let recorded = chosen.map(c => "\"\{c}\"").join(", ")
    fresh[@skeleton.record_path] = fresh[@skeleton.record_path] +
      "capabilities = [\{recorded}]\n"
    let tests = fresh.keys().filter(path => path.has_suffix("test.mbt"))
    for path in tests {
      let source = path
        .replace(old="main/words_wbtest.mbt", new="main/main.mbt")
        .replace(old="_wbtest.mbt", new=".mbt")
        .replace(old="_test.mbt", new=".mbt")
      let files = fresh.copy()
      files.remove(path)
      // Beside the skeleton's own, it is written.
      guard @skeleton.upgrade(files, dir="plans") is Ok(plan) else {
        fail("refused")
      }
      assert_eq(plan.written.map(w => w.path), [path])
      assert_eq(plan.left.map(l => l.path), [])
      // Beside one whose header was deleted, or edited under it, it is not.
      let own = @skeleton.unheaded(source, fresh[source]).unwrap().1
      for text in [own, fresh[source] + "// mine\n"] {
        files[source] = text
        guard @skeleton.upgrade(files, dir="plans") is Ok(plan) else {
          fail("refused")
        }
        assert_eq(plan.written.map(w => w.path), [])
        guard plan.left.iter().find_first(l => l.path == path) is Some(left) else {
          fail("\{path} is not left")
        }
        assert_eq(
          left.why,
          "missing, and not written: it tests the skeleton's `\{source}`, and the tool keeps its own, which it may not compile against",
        )
        assert_true(!left.integrate)
        assert_true(left.fix.contains("`<scratch>/\{path}`"), msg=left.fix)
      }
    }
  }
  // The pair a tool was seen to stop compiling on is among them.
  assert_true(
    @skeleton.files("plans")
    .iter()
    .any(f => f.0 == "scratch/scratch_wbtest.mbt"),
  )
}

///|
test "upgrade leaves out missing words and their test when the tool keeps its own core" {
  let files = taken_over("cmd/main/main.mbt", body => body)
  let words = ["core/words.mbt", "core/words_test.mbt"]
  for path in words {
    files.remove(path)
  }
  // The tool's own main alone does not keep the core's words out.
  guard @skeleton.upgrade(files, dir="plans") is Ok(plan) else {
    fail("refused")
  }
  assert_eq(plan.written.map(w => w.path), words)
  let core = "core/core.mbt"
  files[core] = skeleton_body(core, []).replace(
    old="Doctor(findings~",
    new="Doctor(reviewer~ : String, findings~",
  )
  guard @skeleton.upgrade(files, dir="plans") is Ok(plan) else {
    fail("refused")
  }
  assert_eq(plan.written.map(w => w.path), [])
  let left = plan.left.filter(l => words.contains(l.path))
  assert_eq(left.map(l => l.path), words)
  assert_true(left[0].fix.contains("answers in JSON alone"), msg=left[0].fix)
  for file in left {
    assert_true(file.why.contains(core), msg=file.why)
    assert_true(file.fix.contains("`<scratch>/\{file.path}`"), msg=file.fix)
    assert_true(!file.integrate)
  }
}
