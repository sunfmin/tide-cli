///|
/// The files of a tool `plans` as `tide-cli new` writes them, by path.
fn fresh() -> Map[String, String] {
  let files : Map[String, String] = Map([])
  for file in @skeleton.files("plans") {
    files[file.0] = file.1
  }
  files
}

///|
/// Makes the skeleton's file at `path` the tool's own, its header deleted,
/// then rewrites what it holds with `edit`.
fn own(
  files : Map[String, String],
  path : String,
  edit : (String) -> String,
) -> Unit {
  let text = files[path]
  let body = match @skeleton.unheaded(path, text) {
    Some((_, body)) => body
    None => text
  }
  files[path] = edit(body)
}

///|
/// The drift of `files`, read as a tool's (no newest agent-cli).
fn drift(files : Map[String, String]) -> Array[@drift.Finding] {
  @drift.findings(files, newest_agent_cli=None)
}

///|
/// The rules of `findings`, as their codes.
fn codes(findings : Array[@drift.Finding]) -> Array[String] {
  findings.map(f => @help.Table::code(f.rule))
}

///|
test "a tool fresh from tide-cli new has no drift" {
  let found = drift(fresh())
  assert_eq(found, [])
  let (answer, exit) = @drift.next(
    { findings: found, unchecked: [], },
    by="tide-cli test",
    all=false,
  )
  assert_eq(exit, 0)
  assert_eq(answer, {
    "by": "tide-cli test",
    "counts": {},
    "next": "nothing to do: `tide-cli doctor` finds no drift",
    "task": Json::null(),
  })
}

///|
test "a skeleton file edited under its header is edited, not the skeleton's" {
  let files = fresh()
  files["core/core.mbt"] = files["core/core.mbt"] + "\n///|\nlet x = 1\n"
  let found = drift(files)
  assert_eq(codes(found), ["edited"])
  assert_eq(
    found[0].finding,
    "`core/core.mbt` is headed as the skeleton's and was edited under its header",
  )
  assert_eq(found[0].files, ["core/core.mbt"])
  assert_true(
    found[0].fix.has_prefix(
      "make it the tool's own by deleting its header line",
    ),
  )
}

///|
test "a skeleton file of an older skeleton, or one this skeleton does not write" {
  let files = fresh()
  let path = "help/help.mbt"
  let ours = @skeleton.unheaded(path, files[path]).unwrap().1
  files[path] = @skeleton.headed(path, ours + "\n///|\nlet older = 1\n").replace(
    old="skeleton \{@skeleton.VERSION},",
    new="skeleton 0,",
  )
  files["core/old.mbt"] = @skeleton.headed(
    "core/old.mbt", "///|\nlet old = 1\n",
  )
  let found = drift(files)
  assert_eq(codes(found), ["skeleton", "skeleton"])
  assert_eq(
    found[0].finding,
    "`core/old.mbt` is headed as skeleton \{@skeleton.VERSION}'s, and this tide-cli's skeleton \{@skeleton.VERSION} writes no such file",
  )
  assert_eq(
    found[0].fix,
    "delete it, or make it the tool's own by deleting its header line",
  )
  assert_eq(
    found[1].finding,
    "`help/help.mbt` is as skeleton 0 wrote it, not as this tide-cli's skeleton \{@skeleton.VERSION} writes it",
  )
  assert_eq(
    found[1].fix,
    "run `tide-cli upgrade`, which writes it as this tide-cli does",
  )
}

///|
test "no gate.sh is a gate finding, and no release dry is asked of it" {
  let files = fresh()
  files.remove("gate.sh")
  let found = drift(files)
  assert_eq(codes(found), ["gate"])
  assert_eq(found[0].files, ["gate.sh"])
  assert_true(
    found[0].fix.contains(
      "`tide-cli new plans --dir <scratch>` writes it at `<scratch>/gate.sh`",
    ),
    msg=found[0].fix,
  )
}

///|
test "each step gate.sh lacks is a finding of its own" {
  for
    step in [
      ("moon fmt --check", "moon fmt --check"),
      ("moon check --deny-warn", "moon check --deny-warn --target native"),
      ("moon prove", "moon prove"),
      ("slimfit check", "slimfit check"),
      ("moon build --release", "moon build --target native --release"),
      ("docfit check", "docfit check"),
      ("truefit check", "truefit check"),
    ] {
    let files = fresh()
    own(files, "gate.sh", gate => {
      gate.replace(old="\n\{step.1}\n", new="\n# \{step.1}\n")
    })
    let found = drift(files)
    assert_eq(
      found,
      [
        {
          rule: GateStep,
          // The skeleton's gate asks truefit its version before its check.
          finding: if step.0 == "truefit check" {
            "`gate.sh` does not run `truefit check`: it only asks `truefit --version`"
          } else {
            "`gate.sh` does not run `\{step.0}`"
          },
          fix: "add `\{step.0}` to `gate.sh` where `tide-cli help gate` places it",
          files: ["gate.sh"],
        },
      ],
      msg=step.0,
    )
  }
}

///|
/// The gate up to skeleton 21 ran `truefit contract`, which judges only the
/// stand-ins `truefit.toml` declares: its fix replaces it with `truefit
/// check`. A step named only in a comment or a message is not run.
test "a gate running truefit contract, or naming truefit check only in a comment or a message, does not run truefit check" {
  for
    edit in [
      (gate : String) => {
        gate.replace(old="\ntruefit check\n", new="\ntruefit contract\n")
      },
      gate => gate.replace(old="\ntruefit check\n", new="\n# truefit check\n"),
    ] {
    let files = fresh()
    own(files, "gate.sh", edit)
    let found = drift(files)
    assert_eq(codes(found), ["gate_step"])
    assert_true(
      found[0].finding.has_prefix("`gate.sh` does not run `truefit check`"),
      msg=found[0].finding,
    )
  }
  let files = fresh()
  own(files, "gate.sh", gate => {
    gate.replace(
      old="\ntruefit check\n",
      new="\ntruefit contract\ntruefit promise\n",
    )
  })
  assert_true(
    drift(files)[0].fix.has_prefix(
      "replace `gate.sh`'s `truefit contract` and any `truefit promise` with `truefit check`",
    ),
  )
  let files = fresh()
  own(files, "gate.sh", gate => {
    gate.replace(
      old="\ntruefit check\n",
      new="\n./bin/truefit check >/dev/null\n",
    )
  })
  assert_eq(drift(files), [])
}

///|
/// A tool's truefit.toml is a seed: one written up to skeleton 21 lists its
/// tests by running the suite.
test "a truefit.toml listing its tests by running moon test is a finding, one in a comment is not" {
  let files = fresh()
  let old = "tests = \". scripts/moon-path && moon test --target native -v 2>&1 | sed -n 's/.*(\\\"\\\\(.*\\\\)\\\") ok$/\\\\1/p'\""
  files["truefit.toml"] = files["truefit.toml"].replace(
    old="tests = \"scripts/test-names.sh\"",
    new=old,
  )
  let found = drift(files)
  assert_eq(codes(found), ["tests"])
  assert_eq(found[0].files, ["truefit.toml"])
  assert_true(
    found[0].fix.has_prefix(
      "set `tests = \"scripts/test-names.sh\"` under `[promises]`",
    ),
  )
  files["truefit.toml"] = files["truefit.toml"].replace(
    old~,
    new="# \{old}\ntests = \"scripts/promise-tests\"",
  )
  assert_eq(drift(files), [])
}

///|
test "the toolchain not followed: gate.sh not sourcing scripts/moon-path, or a .moon-version nothing reads" {
  let files = fresh()
  own(files, "gate.sh", gate => {
    gate
    .split("\n")
    .filter(line => line != ". scripts/moon-path")
    .collect()
    .join("\n")
  })
  let found = drift(files)
  assert_eq(codes(found), ["toolchain"])
  assert_eq(
    found[0].finding,
    "`gate.sh` does not source `scripts/moon-path`, which names the toolchain",
  )
  // A gate the tool owns, still holding moon to an older skeleton's pin.
  let files = fresh()
  own(files, "gate.sh", gate => {
    gate.replace(
      old=". scripts/moon-path\n",
      new=". scripts/moon-path\n[ \"$(moon version)\" = \"$(cat .moon-version)\" ]\n",
    )
  })
  let found = drift(files)
  assert_eq(codes(found), ["toolchain"])
  assert_eq(
    found[0].finding,
    "`gate.sh` reads `.moon-version`: it holds moon to a pin, not to the toolchain `scripts/moon-path` names",
  )
  // An older skeleton's pin, the tool's own: the gate no longer reads it.
  let files = fresh()
  files[".moon-version"] = "moon 0.1.20261126 (ccd306a 2026-11-26)\n"
  let found = drift(files)
  assert_eq(codes(found), ["toolchain"])
  assert_eq(found[0].files, [".moon-version"])
}

///|
test "an [idle] tasks line that does not source scripts/moon-path" {
  let files = fresh()
  files["factorium.toml"] = files["factorium.toml"].replace(
    old=". scripts/moon-path && ",
    new="",
  )
  let found = drift(files)
  assert_eq(codes(found), ["toolchain"])
  assert_eq(found[0].files, ["factorium.toml"])
  assert_true(
    found[0].fix.has_prefix("start `tasks` with `. scripts/moon-path && `"),
  )
  // No tasks line, nothing to source it.
  files["factorium.toml"] = files["factorium.toml"]
    .split("\n")
    .filter(line => !line.trim().has_prefix("tasks"))
    .collect()
    .join("\n")
  assert_eq(drift(files), [])
}

///|
test "the release: no release script, no [cut], and no release dry in the gate" {
  let files = fresh()
  files.remove("packaging/release.sh")
  files["factorium.toml"] = files["factorium.toml"].replace(
    old="[cut]",
    new="[uncut]",
  )
  own(files, "gate.sh", gate => {
    gate
    .split("\n")
    .filter(line => !line.contains("release.sh dry"))
    .collect()
    .join("\n")
  })
  let found = drift(files)
  assert_eq(codes(found), ["release", "release", "release"])
  assert_eq(found.map(f => f.files), [
    ["packaging/release.sh"],
    ["factorium.toml"],
    ["gate.sh"],
  ])
  assert_true(found[1].fix.contains("`sunfmin/tap/plans`"), msg=found[1].fix)
}

///|
test "the release: a [cut] whose step waits for the tap, release.sh cut with no wait, says the two lines to write" {
  let files = fresh()
  let split = "steps = [\"packaging/release.sh prepare $FACTORIUM_VERSION\"]\nwait = \"packaging/release.sh wait $FACTORIUM_VERSION\"\n"
  assert_true(files["factorium.toml"].contains(split))
  // As a tool made before skeleton 33 has it, a step after it too.
  files["factorium.toml"] = files["factorium.toml"].replace(
    old=split,
    new="steps = [\"packaging/release.sh cut $FACTORIUM_VERSION\", \"scripts/qa-trial-next.sh --cut $FACTORIUM_VERSION\"]\n",
  )
  let found = drift(files)
  assert_eq(codes(found), ["release"])
  assert_eq(found[0].files, ["factorium.toml"])
  assert_true(
    found[0].fix.contains(
      "`steps = [\"packaging/release.sh prepare $FACTORIUM_VERSION\"]` and `wait = \"packaging/release.sh wait $FACTORIUM_VERSION\"`",
    ),
    msg=found[0].fix,
  )
  assert_true(
    found[0].fix.contains("goes into `wait` after it"),
    msg=found[0].fix,
  )
  // A `wait` in a table after `[cut]` is not the cut's.
  let unsplit = files["factorium.toml"]
  files["factorium.toml"] = unsplit + "\n[later]\nwait = \"true\"\n"
  assert_eq(codes(drift(files)), ["release"])
  files["factorium.toml"] = unsplit
  // A tool whose own script's `cut` is the host's part, with a wait, is
  // split already.
  files["factorium.toml"] = files["factorium.toml"].replace(
    old="--cut $FACTORIUM_VERSION\"]\n",
    new="--cut $FACTORIUM_VERSION\"]\nwait = \"packaging/release.sh wait $FACTORIUM_VERSION\"\n",
  )
  assert_eq(drift(files), [])
}

///|
test "no doctor command names the tool's commands as its fix's files" {
  let files = fresh()
  for path in ["cmd/main/main.mbt", "core/request.mbt"] {
    own(files, path, text => {
      text.replace_all(old="\"doctor\"", new="\"status\"")
    })
  }
  let found = drift(files)
  assert_eq(codes(found), ["doctor"])
  assert_true(found[0].files.contains("cmd/main/main.mbt"))
  assert_true(found[0].files.iter().all(p => p.has_prefix("cmd/")))
}

///|
test "a --version not stamped, by its package or by no source answering it" {
  let files = fresh()
  own(files, "cmd/main/moon.pkg", pkg => {
    let at = pkg.find("// `--version`").unwrap_or(pkg.length())
    pkg[:at].to_owned()
  })
  let found = drift(files)
  assert_eq(codes(found), ["version"])
  assert_eq(
    found[0].finding,
    "the binary's `--version` is not stamped by a pre-build of cmd/main",
  )
  assert_eq(found[0].files, ["cmd/main/moon.pkg"])
}

///|
test "without cmd/main, the binaries are the packages that make an executable" {
  let files = fresh()
  let main = @skeleton.unheaded("cmd/main/moon.pkg", files["cmd/main/moon.pkg"]).unwrap().1.replace(
    old="pkgtype(kind: \"executable\")",
    new="",
  )
  files.remove("cmd/main/moon.pkg")
  // Its imports kept, by a package that makes no executable.
  files["lib/moon.pkg"] = main
  let found = drift(files)
  assert_eq(codes(found), ["version"])
  assert_eq(
    found[0].finding,
    "the tool has no binary package, so no stamped `--version`",
  )
  assert_eq(found[0].files, ["cmd/main/moon.pkg"])
  // An executable elsewhere, stamped as cmd/main's was.
  files["app/moon.pkg"] = main + "\noptions(\"is-main\": true)\n"
  files["bin/moon.pkg"] = "options(kind: \"executable\")\n"
  let found = drift(files)
  assert_eq(codes(found), [])
  files.remove("app/moon.pkg")
  let found = drift(files)
  assert_eq(codes(found), ["version"])
  assert_eq(
    found[0].finding,
    "the binary's `--version` is not stamped by a pre-build of bin",
  )
  assert_eq(found[0].files, ["bin/moon.pkg"])
}

///|
test "the help library and the output contract unused" {
  let files = fresh()
  for path in ["cmd/main/moon.pkg", "core/moon.pkg"] {
    own(files, path, pkg => {
      pkg
      .replace(old="  \"plans/help\",\n", new="")
      .replace(old="  \"plans/output\",\n", new="")
    })
  }
  let found = drift(files)
  assert_eq(codes(found), ["help", "output"])
  assert_eq(
    found[0].finding,
    "no package imports `plans/help`, the help library",
  )
  assert_eq(
    found[1].finding,
    "no package imports `plans/output`, the output contract",
  )
}

///|
test "no README and no skill" {
  let files = fresh()
  files.remove("README.md")
  files.remove("skills/plans/SKILL.md")
  let found = drift(files)
  assert_eq(codes(found), ["readme", "skill"])
  assert_eq(found.map(f => f.files), [["README.md"], ["skills/plans/SKILL.md"]])
  assert_true(found[1].fix.has_prefix("write `skills/plans/SKILL.md`"))
}

///|
test "a tool's .agent-cli-rev is held to this tide-cli's pin" {
  let files = fresh()
  files[".agent-cli-rev"] = "0".repeat(40) + "\n"
  let found = drift(files)
  assert_eq(codes(found), ["agent_cli_rev"])
  let prefix = "`.agent-cli-rev` names agent-cli \{"0".repeat(40)}; this tide-cli pins "
  assert_true(found[0].finding.has_prefix(prefix), msg=found[0].finding)
  let pinned = found[0].finding[prefix.length():].to_owned()
  assert_true(pinned != "0".repeat(40) && pinned != "")
  assert_true(found[0].fix.contains("write \{pinned} to `.agent-cli-rev`"))
  files[".agent-cli-rev"] = "\{pinned}\n"
  assert_eq(drift(files), [])
}

///|
test "tide-cli's own .agent-cli-rev is held to agent-cli's newest commit" {
  let files : Map[String, String] = {
    "moon.mod": "name = \"sunfmin/tide-cli\"\n",
    ".agent-cli-rev": "0".repeat(40) + "\n",
  }
  assert_true(@drift.is_tide_cli(files))
  assert_true(!@drift.is_tide_cli(fresh()))
  let agent_cli = (newest : String?) => {
    @drift.findings(files, newest_agent_cli=newest).filter(f => {
      f.rule == AgentCli || f.rule == AgentCliRev
    })
  }
  let newest = "1".repeat(40)
  assert_eq(agent_cli(Some(newest)), [
    {
      rule: AgentCli,
      finding: "agent-cli's newest commit is \{newest}; `.agent-cli-rev` pins \{"0".repeat(40)}",
      fix: "read agent-cli's changes since \{"0".repeat(40)}, then, in a commit of its own, write \{newest} to `.agent-cli-rev`, run `TIDE_CLI_RULES=write moon test --target native rules` and adapt the topics they change",
      files: [".agent-cli-rev"],
    },
  ])
  assert_eq(agent_cli(Some("0".repeat(40))), [])
  assert_eq(agent_cli(None), [])
}

///|
test "doctor answers each finding, each rule's count and what it left unchecked" {
  let files = fresh()
  files.remove("README.md")
  files["core/core.mbt"] = files["core/core.mbt"] + "\n///|\nlet x = 1\n"
  files["help/help.mbt"] = files["help/help.mbt"] + "\n///|\nlet x = 1\n"
  let found = drift(files)
  assert_eq(codes(found), ["edited", "edited", "readme"])
  let answer = @drift.doctor({
    findings: found,
    unchecked: ["agent_cli: unread"],
  })
  guard answer is Object(answer) else { fail(answer.stringify()) }
  assert_eq(answer.get("counts"), Some({ "edited": 2, "readme": 1 }))
  assert_eq(answer.get("unchecked"), Some(["agent_cli: unread"]))
  assert_eq(
    answer.get("findings"),
    Some(Json::array(found.map(ToJson::to_json))),
  )
  assert_eq(ToJson::to_json(found[2]), {
    "rule": "readme",
    "finding": "there is no `README.md`",
    "fix": Json::string(found[2].fix),
    "files": Json::array([Json::string("README.md")]),
  })
}

///|
test "next answers a task per rule, its fixes and files each once" {
  let files = fresh()
  files.remove("README.md")
  files["core/core.mbt"] = files["core/core.mbt"] + "\n///|\nlet x = 1\n"
  files["help/help.mbt"] = files["help/help.mbt"] + "\n///|\nlet x = 1\n"
  let found = drift(files)
  let edited = found.filter(f => f.rule == Edited)
  let (all, _) = @drift.next(
    { findings: found, unchecked: [], },
    by="tide-cli test",
    all=true,
  )
  guard all is Object(all) && all.get("tasks") is Some(Array(tasks)) else {
    fail(all.stringify())
  }
  assert_eq(all.get("by"), Some(Json::string("tide-cli test")))
  assert_eq(all.get("counts"), Some({ "drift-edited": 2, "drift-readme": 1 }))
  assert_eq(
    all.get("next"),
    Some(
      Json::string(
        "do each task by its steps, then check its accept and commit",
      ),
    ),
  )
  assert_eq(tasks.length(), 2)
  assert_eq(tasks[0], {
    "kind": "drift-edited",
    "summary": "2 files: \{@help.Table::help(@drift.Rule::Edited)}",
    "files": ["core/core.mbt", "help/help.mbt"],
    "evidence": [edited[0].finding, edited[1].finding],
    "steps": Json::string(
      "\{edited[0].fix}; \{edited[1].fix}; then run `./gate.sh` and commit",
    ),
    "accept": "`tide-cli doctor` answers no `edited` finding of these files (none whose `rule` is `edited` and whose `files` holds one of them), and its `unchecked` names no `edited` (none begins `edited: `): the rule was read on them and holds. Another rule's findings or `unchecked`, and doctor's exit, 0 whatever it finds, say nothing of this task",
  })
  guard tasks[1] is Object(readme) else { fail(tasks[1].stringify()) }
  assert_eq(
    readme.get("summary"),
    Some(Json::string("there is no `README.md`")),
  )
  // Two findings with one fix and one file: each once.
  let twice = [found[2], found[2]]
  guard @drift.next({ findings: twice, unchecked: [], }, by="t", all=false)
    is (Object(first), _) &&
    first.get("task") is Some(Object(task)) else {
    fail("no task")
  }
  assert_eq(task.get("files"), Some(["README.md"]))
  assert_eq(
    task.get("steps"),
    Some(Json::string("\{found[2].fix}; then run `./gate.sh` and commit")),
  )
  assert_eq(first.get("tasks"), None)
}

///|
/// The tool `plans` with `chosen` added, as `tide-cli add` writes it.
fn with_capabilities(chosen : Array[String]) -> Map[String, String] raise {
  let files = fresh()
  for c in chosen {
    guard @skeleton.add(files, c, dir="plans") is Ok(plan) else {
      fail("\{c} refused")
    }
    for w in plan.written {
      files[w.path] = w.text
    }
  }
  files
}

///|
test "an edited file's fix writes the skeleton's with the capabilities the record holds" {
  let files = with_capabilities(["jobs"])
  for path in ["jobs/jobs.mbt", "core/core.mbt"] {
    files[path] = files[path] + "// mine\n"
  }
  let found = drift(files)
  assert_eq(codes(found), ["edited", "edited"])
  for f in found {
    assert_true(
      f.fix.contains(
        "take the skeleton's back: running `tide-cli new plans --dir <scratch>`, then `tide-cli add db --dir <scratch>`, then `tide-cli add stream --dir <scratch>`, then `tide-cli add jobs --dir <scratch>` writes it at `<scratch>/\{f.files[0]}`, headed `// tide-cli skeleton \{@skeleton.VERSION}, ",
      ) &&
      f.fix.has_prefix(
        "make it the tool's own by deleting its header line, which keeps your edits, or",
      ),
      msg=f.fix,
    )
  }
}

///|
test "an edited file's fix names no command where no record or no template says how the skeleton writes it" {
  // No record: a capability's file is not written by `new` alone.
  let files = with_capabilities(["jobs"])
  files["jobs/jobs.mbt"] = files["jobs/jobs.mbt"] + "// mine\n"
  files.remove(@skeleton.record_path)
  let found = drift(files)
  guard found.filter(f => f.rule == Edited) is [edited] else {
    fail("not one edited")
  }
  assert_true(
    edited.fix.has_suffix(
      "no tide-cli.toml records the capabilities the tool chose, and `jobs/jobs.mbt` is a file of `jobs`, so no command writes it as the tool's skeleton would: record in `capabilities` each capability the tool chose, then ask again",
    ),
    msg=edited.fix,
  )
  // Its other files, current, are not called files no skeleton writes.
  for f in found.filter(f => f.rule == Skeleton) {
    assert_true(f.finding.contains(" record"), msg=f.finding)
    assert_true(!f.fix.contains("delete"), msg=f.fix)
  }
  assert_true(found.length() > 1)
  // A record without the capability whose file it is.
  let files = with_capabilities(["db"])
  files["db/db.mbt"] = files["db/db.mbt"] + "// mine\n"
  files[@skeleton.record_path] = "name = \"plans\"\nskeleton = \{@skeleton.VERSION}\n"
  guard drift(files).filter(f => f.rule == Edited) is [found] else {
    fail("not one edited")
  }
  assert_true(found.fix.contains("`capabilities` holds no `db`"), msg=found.fix)
  assert_true(!found.fix.contains("tide-cli new"), msg=found.fix)
  // A file of a template this skeleton no longer has.
  let files = fresh()
  files["core/old.mbt"] = @skeleton.headed(
      "core/old.mbt", "///|\nlet old = 1\n",
    ) +
    "// mine\n"
  guard drift(files) is [found] else { fail("not one finding") }
  assert_true(
    found.fix.has_suffix(
      "this tide-cli's skeleton writes no `core/old.mbt`, so no command writes it again",
    ),
    msg=found.fix,
  )
}

///|
test "next answers an incomplete scan's unchecked and why, apart from nothing to do, and exits 0 unless strict" {
  let unread = "agent_cli: `git ls-remote` answered no commit"
  for with_drift in [false, true] {
    let files = fresh()
    if with_drift {
      files.remove("README.md")
    }
    let complete : @drift.Scan = { findings: drift(files), unchecked: [], }
    let incomplete = { ..complete, unchecked: [unread], }
    for all in [false, true] {
      let (answer, exit) = @drift.next(incomplete, by="t", all~)
      assert_eq(exit, 0)
      guard answer is Object(answer) && answer.get("next") is Some(String(next)) else {
        fail(answer.stringify())
      }
      // Its keys are a complete scan's: the reason is in `next` alone.
      let (whole, _) = @drift.next(complete, by="t", all~)
      assert_eq(Json::object(answer).object_keys(), whole.object_keys())
      assert_true(next.contains("not checked: \{unread}"), msg=next)
      assert_true(!next.contains("nothing to do"), msg=next)
      // The tasks are the complete scan's: the same, as is their form.
      guard whole is Object(whole) else { fail("") }
      let key = if all { "tasks" } else { "task" }
      assert_eq(answer.get(key), whole.get(key))
      assert_eq(answer.get("counts"), whole.get("counts"))
      assert_eq(whole.get("unchecked"), None)
      // --strict: the same answer with `error`, and its own exit.
      let (strict, exit) = @drift.next(incomplete, by="t", all~, strict=true)
      assert_eq(exit, @drift.UNCHECKED)
      assert_true(exit != 0 && exit != 1)
      guard strict is Object(strict) else { fail("") }
      assert_eq(
        strict.get("error"),
        Some(Json::string("the scan is incomplete: not checked: \{unread}")),
      )
      assert_eq(strict.get("unchecked"), Some([Json::string(unread)]))
      strict.remove("error")
      strict.remove("unchecked")
      assert_eq(Json::object(strict), Json::object(answer))
      // A complete scan under --strict answers and exits as without it.
      assert_eq(
        @drift.next(complete, by="t", all~, strict=true),
        @drift.next(complete, by="t", all~),
      )
    }
  }
}

///|
test "a scan reads agent-cli's newest commit into the findings, or names it unchecked, and a tool's never" {
  let files = fresh()
  assert_eq(@drift.scan(files, newest_agent_cli=None).unchecked, [])
  let scan = @drift.scan(files, newest_agent_cli=Some(Err("offline")))
  assert_eq(scan.unchecked, ["agent_cli: offline"])
  assert_eq(scan.findings, drift(files))
}

///|
/// The keys of a JSON object, sorted; none of anything else.
fn Json::object_keys(self : Json) -> Array[String] {
  guard self is Object(object) else { return [] }
  let keys = object.keys().collect()
  keys.sort()
  keys
}

///|
test "a gate step printed, asked its version or commented out is not run" {
  for
    edit in [
      (
        "slimfit check", "echo \"slimfit check\"", ": it only prints it (`echo slimfit check`)",
      ),
      (
        "slimfit check", "printf 'slimfit check\\n'", ": it only prints it (`printf slimfit check\\n`)",
      ),
      (
        "slimfit check", "slimfit --version", ": it only asks `slimfit --version`",
      ),
      ("slimfit check", "# slimfit check", ""),
      (
        "docfit check", "echo docfit check >&2", ": it only prints it (`echo docfit check`)",
      ),
    ] {
    let files = fresh()
    own(files, "gate.sh", gate => {
      gate.replace(old="\n\{edit.0}\n", new="\n\{edit.1}\n")
    })
    assert_eq(
      drift(files),
      [
        {
          rule: GateStep,
          finding: "`gate.sh` does not run `\{edit.0}`\{edit.2}",
          fix: "add `\{edit.0}` to `gate.sh` where `tide-cli help gate` places it",
          files: ["gate.sh"],
        },
      ],
      msg=edit.1,
    )
  }
}

///|
test "a gate step run with arguments of the tool's own, by path, or in a condition is run" {
  for
    line in [
      "slimfit check --verbose", "/opt/homebrew/bin/slimfit check", "if slimfit check; then :; fi",
      "SLIMFIT_LOG=1 slimfit check 2>&1 | tee check.log", "time slimfit check",
    ] {
    let files = fresh()
    own(files, "gate.sh", gate => {
      gate.replace(old="\nslimfit check\n", new="\n\{line}\n")
    })
    let scan = @drift.scan(files, newest_agent_cli=None)
    assert_eq(scan, { findings: [], unchecked: [], }, msg=line)
  }
}

///|
test "a gate step run only through a wrapper is unchecked, with how to verify it, and no finding" {
  for
    line in [
      "retry slimfit check", "\"$SLIMFIT\" check", "sh -c 'slimfit check'",
    ] {
    let files = fresh()
    own(files, "gate.sh", gate => {
      gate.replace(old="\nslimfit check\n", new="\n\{line}\n")
    })
    let scan = @drift.scan(files, newest_agent_cli=None)
    assert_eq(scan.findings, [], msg=line)
    assert_eq(scan.unchecked.length(), 1, msg=line)
    assert_true(
      scan.unchecked[0].has_prefix(
        "gate_step: `gate.sh` runs `slimfit check` only through `",
      ),
      msg=scan.unchecked[0],
    )
    assert_true(
      scan.unchecked[0].contains(
        "a stand-in `slimfit` first on PATH that records its arguments",
      ),
      msg=scan.unchecked[0],
    )
    // Strict refuses it as unchecked; the default answers as ever.
    let (_, exit) = @drift.next(scan, by="t", all=true, strict=true)
    assert_eq(exit, @drift.UNCHECKED)
    let (_, exit) = @drift.next(scan, by="t", all=true)
    assert_eq(exit, 0)
  }
}

///|
test "an [idle] tasks line that runs no next of a fit's or tide-cli's, or only asks its version" {
  for
    producer in [
      (
        "slimfit next", " && slimfit next --all --sample 5", "slimfit next --all --sample 5",
      ),
      ("truefit next", " && truefit next --all", "truefit next --all"),
      ("docfit next", " && docfit next --all", "docfit next --all"),
      (
        "tide-cli next --json", " && tide-cli next --all --json", "tide-cli next --all --json",
      ),
    ] {
    let files = fresh()
    files["factorium.toml"] = files["factorium.toml"].replace(
      old=producer.1,
      new="",
    )
    let found = drift(files)
    assert_eq(codes(found), ["idle"], msg=producer.0)
    assert_eq(
      found[0].finding,
      "`factorium.toml`'s `[idle] tasks` does not run `\{producer.0}`: it only asks `\{producer.0.split(" ").next().unwrap()} --version`, so factorium files none of its tasks",
    )
    assert_true(
      found[0].fix.has_prefix(
        "make `tasks` run `\{producer.2}`, once, after the `--version` lines",
      ),
      msg=found[0].fix,
    )
  }
  // tide-cli's answer in words, which factorium cannot parse.
  let files = fresh()
  files["factorium.toml"] = files["factorium.toml"].replace(
    old="tide-cli next --all --json",
    new="tide-cli next --all",
  )
  let found = drift(files)
  assert_eq(codes(found), ["idle"])
  assert_eq(
    found[0].finding,
    "`factorium.toml`'s `[idle] tasks` does not run `tide-cli next --json`: it runs `tide-cli next --all`, without all of it, so factorium files none of its tasks",
  )
  // Echoed, it is not run either.
  let files = fresh()
  files["factorium.toml"] = files["factorium.toml"].replace(
    old="&& slimfit next --all --sample 5",
    new="&& echo slimfit next --all --sample 5",
  )
  let found = drift(files)
  assert_eq(codes(found), ["idle"])
  assert_true(
    found[0].finding.contains("it only prints it"),
    msg=found[0].finding,
  )
  // Its own arguments, kept.
  let files = fresh()
  files["factorium.toml"] = files["factorium.toml"].replace(
    old="slimfit next --all --sample 5",
    new="slimfit next --all --sample 9",
  )
  assert_eq(drift(files), [])
}

///|
/// What `slimfit doctor` found, as the scan is handed it: the baseline there
/// unless a finding says it is not, git knowing no version of either file.
fn slimfit(
  findings : Array[(String, String, String)],
  restore~ : Map[String, String] = Map([]),
  baseline~ : Bool = true,
) -> @drift.Slimfit {
  { findings, restore, baseline, }
}

///|
test "slimfit set up, by slimfit doctor's judgement, has no finding; the host's noise neither" {
  let files = fresh()
  let noise = slimfit([
    ("host_busy", "the 1-minute load is 16.6 on 18 cores", "time it later"),
    ("no_target", "no [check] target and no origin/HEAD", "set target"),
    ("tool_missing", "moon is not installed", "install it"),
  ])
  assert_eq(@drift.scan(files, newest_agent_cli=None, slimfit=Ok(noise)), {
    findings: [],
    unchecked: [],
  })
  // slimfit unread: unchecked, with why.
  let scan = @drift.scan(
    files,
    newest_agent_cli=None,
    slimfit=Err("`slimfit doctor` could not be run"),
  )
  assert_eq(scan.unchecked, ["slimfit: `slimfit doctor` could not be run"])
  assert_eq(scan.findings, [])
}

///|
test "a slimfit.toml or baseline lost is taken back from its last known version" {
  let files = fresh()
  let lost = slimfit(
    [
      (
        "no_baseline", "no .slimfit/baseline.json: `slimfit check` holds nothing",
        "`slimfit init` (it keeps slimfit.toml), then commit the baseline",
      ),
    ],
    restore={
      ".slimfit/baseline.json": "git checkout abc^ -- .slimfit/baseline.json",
    },
    baseline=false,
  )
  let found = @drift.findings(files, newest_agent_cli=None, slimfit=lost)
  assert_eq(found, [
    {
      rule: Slimfit,
      finding: "slimfit: no .slimfit/baseline.json: `slimfit check` holds nothing",
      fix: "take back its last known version: `git checkout abc^ -- .slimfit/baseline.json`",
      files: [".slimfit/baseline.json"],
    },
  ])
  // Never recorded: measured by slimfit init, as slimfit says.
  let never = slimfit(lost.findings, baseline=false)
  let found = @drift.findings(files, newest_agent_cli=None, slimfit=never)
  assert_eq(
    found[0].fix,
    "no version of it was ever recorded, so measure it: `slimfit init` (it keeps slimfit.toml), then commit the baseline",
  )
  // slimfit.toml lost, the baseline kept: taken back, no init.
  let config = slimfit(
    [("no_config", "no slimfit.toml", "time it first, then `slimfit init`")],
    restore={ "slimfit.toml": "git checkout HEAD -- slimfit.toml" },
  )
  let found = @drift.findings(files, newest_agent_cli=None, slimfit=config)
  assert_eq(codes(found), ["slimfit"])
  assert_eq(found[0].files, ["slimfit.toml"])
  assert_eq(
    found[0].fix,
    "take back its last known version: `git checkout HEAD -- slimfit.toml`",
  )
  // Neither ever recorded: the skeleton's seed, then slimfit init.
  let bare = slimfit(config.findings, baseline=false)
  let fix = @drift.findings(files, newest_agent_cli=None, slimfit=bare)[0].fix
  assert_true(
    fix.has_prefix(
      "no version of it was ever recorded: write it as `tide-cli new` does (running `tide-cli new plans --dir <scratch>` writes it at `<scratch>/slimfit.toml`",
    ),
    msg=fix,
  )
  assert_true(
    fix.contains(
      "; `.slimfit/baseline.json` is missing too: no version of it was ever recorded, so measure it: `slimfit init`",
    ),
    msg=fix,
  )
  // Unreadable: slimfit's own fix, or the version git knows.
  let bad = slimfit(
    [
      (
        "bad_config", "slimfit.toml is not valid", "edit slimfit.toml where the fault points",
      ),
    ],
    restore={ "slimfit.toml": "git checkout HEAD -- slimfit.toml" },
  )
  let found = @drift.findings(files, newest_agent_cli=None, slimfit=bad)
  assert_eq(
    found[0].fix,
    "edit slimfit.toml where the fault points; or take back its last known version: `git checkout HEAD -- slimfit.toml`",
  )
}

///|
test "a gate step that only asks for its help is not run, and next answers it" {
  for
    line in [
      "slimfit check --help", "slimfit check -h", "slimfit check --verbose --help",
      "/opt/homebrew/bin/slimfit check -h >/dev/null",
    ] {
    let files = fresh()
    own(files, "gate.sh", gate => {
      gate.replace(old="\nslimfit check\n", new="\n\{line}\n")
    })
    let scan = @drift.scan(files, newest_agent_cli=None)
    assert_eq(scan.unchecked, [], msg=line)
    assert_eq(codes(scan.findings), ["gate_step"], msg=line)
    assert_true(
      scan.findings[0].finding.has_prefix(
        "`gate.sh` does not run `slimfit check`: it only asks `",
      ),
      msg=scan.findings[0].finding,
    )
    let (answer, exit) = @drift.next(scan, by="t", all=true)
    assert_eq(exit, 0, msg=line)
    guard answer is Object(answer) &&
      answer.get("tasks") is Some(Array([Object(task)])) else {
      fail(answer.stringify())
    }
    assert_eq(task.get("kind"), Some(Json::string("drift-gate_step")))
    assert_eq(
      task.get("steps"),
      Some(
        Json::string(
          "add `slimfit check` to `gate.sh` where `tide-cli help gate` places it; then run `./gate.sh` and commit",
        ),
      ),
    )
  }
}

///|
test "a gate step run beside its help, either first, or with --help as an argument, is run" {
  for
    line in [
      "slimfit check --help\nslimfit check", "slimfit check\nslimfit check -h", "slimfit check -- --help",
    ] {
    let files = fresh()
    own(files, "gate.sh", gate => {
      gate.replace(old="\nslimfit check\n", new="\n\{line}\n")
    })
    let scan = @drift.scan(files, newest_agent_cli=None)
    assert_eq(scan, { findings: [], unchecked: [], }, msg=line)
  }
}

///|
test "an [idle] tasks line that only asks a next for its help, and next answers it" {
  let files = fresh()
  files["factorium.toml"] = files["factorium.toml"].replace(
    old="slimfit next --all --sample 5",
    new="slimfit next --help",
  )
  let scan = @drift.scan(files, newest_agent_cli=None)
  assert_eq(scan.unchecked, [])
  assert_eq(codes(scan.findings), ["idle"])
  assert_eq(
    scan.findings[0].finding,
    "`factorium.toml`'s `[idle] tasks` does not run `slimfit next`: it only asks `slimfit next --help`, so factorium files none of its tasks",
  )
  let (answer, exit) = @drift.next(scan, by="t", all=true)
  assert_eq(exit, 0)
  guard answer is Object(answer) &&
    answer.get("tasks") is Some(Array([Object(task)])) else {
    fail(answer.stringify())
  }
  assert_eq(task.get("kind"), Some(Json::string("drift-idle")))
  assert_true(
    task.get("steps") is Some(String(steps)) &&
    steps.has_prefix("make `tasks` run `slimfit next --all --sample 5`"),
  )
  // Its help beside the run, in either order: run.
  for
    edit in [
      "slimfit next --help && slimfit next --all --sample 5", "slimfit next --all --sample 5 && slimfit next -h",
    ] {
    let files = fresh()
    files["factorium.toml"] = files["factorium.toml"].replace(
      old="slimfit next --all --sample 5",
      new=edit,
    )
    assert_eq(@drift.scan(files, newest_agent_cli=None), {
      findings: [],
      unchecked: [],
    })
  }
}

///|
/// Whether `scan` meets the `accept` of a task of rule `code` on `files`,
/// as its words say: no finding of that rule on those files, and no
/// `unchecked` entry of that rule.
fn accepted(scan : @drift.Scan, code : String, files : Array[String]) -> Bool {
  !scan.findings.any(f => {
    @help.Table::code(f.rule) == code && f.files.any(p => files.contains(p))
  }) &&
  !scan.unchecked.any(why => why.has_prefix("\{code}: "))
}

///|
test "a task is accepted only where its rule was read on its files and holds, whatever another rule left unchecked" {
  let files = fresh()
  let lost = slimfit(
    [
      (
        "no_baseline", "no .slimfit/baseline.json: `slimfit check` holds nothing",
        "`slimfit init` (it keeps slimfit.toml), then commit the baseline",
      ),
    ],
    restore={
      ".slimfit/baseline.json": "git checkout -- .slimfit/baseline.json",
    },
    baseline=false,
  )
  let baseline = [".slimfit/baseline.json"]
  // The baseline still lost: the task, and its accept unmet.
  let missing = @drift.scan(files, newest_agent_cli=None, slimfit=Ok(lost))
  let (answer, exit) = @drift.next(missing, by="t", all=true)
  assert_eq(exit, 0)
  guard answer is Object(answer) &&
    answer.get("tasks") is Some(Array([Object(task)])) else {
    fail(answer.stringify())
  }
  assert_eq(task.get("kind"), Some(Json::string("drift-slimfit")))
  guard task.get("accept") is Some(String(accept)) else { fail("no accept") }
  assert_true(
    accept.contains(
      "its `unchecked` names no `slimfit` (none begins `slimfit: `)",
    ),
    msg=accept,
  )
  assert_true(!accepted(missing, "slimfit", baseline))
  // slimfit not to be found: no finding, but unchecked, so not accepted;
  // the default exit 0 and strict's 2 as ever.
  let unread = @drift.scan(
    files,
    newest_agent_cli=None,
    slimfit=Err("`slimfit doctor` could not be run"),
  )
  assert_eq(unread.findings, [])
  assert_true(!accepted(unread, "slimfit", baseline))
  assert_eq(@drift.next(unread, by="t", all=true).1, 0)
  assert_eq(
    @drift.next(unread, by="t", all=true, strict=true).1,
    @drift.UNCHECKED,
  )
  // Taken back and read: accepted.
  let back = @drift.scan(files, newest_agent_cli=None, slimfit=Ok(slimfit([])))
  assert_true(accepted(back, "slimfit", baseline))
  // Another rule unchecked (a gate step behind a wrapper, agent-cli
  // offline): still accepted, though strict refuses the scan.
  own(files, "gate.sh", gate => {
    gate.replace(old="\nslimfit check\n", new="\nretry slimfit check\n")
  })
  let other = @drift.scan(
    files,
    newest_agent_cli=Some(Err("offline")),
    slimfit=Ok(slimfit([])),
  )
  assert_eq(other.findings, [])
  assert_eq(other.unchecked.length(), 2, msg=other.unchecked.join("; "))
  assert_true(accepted(other, "slimfit", baseline))
  assert_eq(@drift.next(other, by="t", all=true).1, 0)
  assert_eq(
    @drift.next(other, by="t", all=true, strict=true).1,
    @drift.UNCHECKED,
  )
}

///|
test "each entry a scan leaves unchecked begins with its rule's code" {
  let files = fresh()
  own(files, "gate.sh", gate => {
    gate.replace(old="\nslimfit check\n", new="\nretry slimfit check\n")
  })
  files["factorium.toml"] = files["factorium.toml"].replace(
    old="&& docfit next --all",
    new="&& $DOCFIT next --all",
  )
  let scan = @drift.scan(
    files,
    newest_agent_cli=Some(Err("offline")),
    slimfit=Err("unread"),
  )
  assert_eq(
    scan.unchecked.map(why => why.split(":").next().unwrap().to_owned()),
    ["agent_cli", "slimfit", "gate_step", "idle"],
  )
}

///|
test "doctor and upgrade read the same files of the skeleton when moon.mod names the module otherwise than the record" {
  let files = fresh()
  files["moon.mod"] = files["moon.mod"].replace(
    old="name = \"plans\"",
    new="name = \"acme/other\"",
  )
  // One file as an older skeleton wrote it, its hash holding; one edited
  // under its header.
  let path = "help/help.mbt"
  let body = @skeleton.unheaded(path, files[path]).unwrap().1
  files[path] = @skeleton.headed(path, body + "\n///|\nlet older = 1\n")
  files["core/core.mbt"] = files["core/core.mbt"] + "// mine\n"
  guard @skeleton.upgrade(files, dir="plans") is Ok(plan) else {
    fail("upgrade refused")
  }
  let found = drift(files)
  let of_rule = (rule : @drift.Rule) => {
    found.filter(f => f.rule == rule).map(f => f.files[0])
  }
  assert_eq(of_rule(Skeleton), plan.written.map(w => w.path))
  assert_eq(of_rule(Skeleton), [path])
  assert_eq(of_rule(Edited), plan.left.map(l => l.path))
  assert_eq(of_rule(Edited), ["core/core.mbt"])
}

///|
test "the release: a wait in a table after [cut] does not split the cut" {
  let files = fresh()
  let split = "steps = [\"packaging/release.sh prepare $FACTORIUM_VERSION\"]\nwait = \"packaging/release.sh wait $FACTORIUM_VERSION\"\n"
  files["factorium.toml"] = files["factorium.toml"].replace(
      old=split,
      new="steps = [\"packaging/release.sh cut $FACTORIUM_VERSION\"]\n",
    ) +
    "\n[later]\nwait = \"packaging/release.sh wait $FACTORIUM_VERSION\"\n"
  let found = drift(files)
  assert_eq(codes(found), ["release"])
  assert_eq(found[0].files, ["factorium.toml"])
}
