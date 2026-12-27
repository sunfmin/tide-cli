///|
/// `gate.sh` as skeleton 1 wrote it before the gate ran its tests under
/// slimfit: a file of an older skeleton, its header's hash holding.
let gate_sh_before_slimfit : String =
  #|#!/bin/sh
  #|# The definition of "may land": the same wherever it runs
  #|# (`tide-cli help gate`).
  #|set -eu
  #|cd "$(dirname "$0")"
  #|start=$(date +%s)
  #|# The moon at $HOME/.moon/bin, at the version .moon-version pins, whatever
  #|# the PATH of the shell that started it: moving it is a change of its own.
  #|PATH="$HOME/.moon/bin:$PATH"
  #|export PATH
  #|want=$(cat .moon-version)
  #|have=$(moon version)
  #|[ "$have" = "$want" ] || { echo "gate: moon is '$have', .moon-version pins '$want'" >&2; exit 1; }
  #|
  #|moon fmt --check
  #|# A warning is an error: a table's missing variant fails here.
  #|moon check --deny-warn --target native
  #|# The pure packages' contracts, alone, before the tests.
  #|moon prove
  #|# The tests, the real binary's among them. slimfit has no MoonBit preset
  #|# yet: `slimfit check` takes this line's place once it has.
  #|moon test --target native
  #|moon build --target native --release
  #|# The documents, each under its kind and within its budget.
  #|docfit check
  #|# Each promise an ADR makes, tied to the test that keeps it.
  #|truefit contract
  #|echo "gate: green in $(( $(date +%s) - start ))s" >&2
  #|

///|
/// Makes the tool at `dir` one an older skeleton wrote: its `gate.sh` as
/// skeleton 1 wrote it before slimfit, and its `service/service.mbt`,
/// `packaging/release.sh` (which skeleton 12 first wrote),
/// `scripts/moon-path` (skeleton 14), `.github/workflows/release.yml`
/// (skeleton 17), `scripts/test-names.sh` (skeleton 22) and
/// `scripts/require-version.sh` (skeleton 59) missing.
async fn older(dir : String) -> Unit {
  @fs.write_text(
    "\{dir}/gate.sh",
    @skeleton.headed("gate.sh", gate_sh_before_slimfit),
    create_mode=CreateOrTruncate,
    permission=0o755,
  )
  @fs.remove("\{dir}/service/service.mbt")
  @fs.remove("\{dir}/packaging/release.sh")
  @fs.remove("\{dir}/scripts/moon-path")
  @fs.remove("\{dir}/scripts/require-version.sh")
  @fs.remove("\{dir}/.github/workflows/release.yml")
  @fs.remove("\{dir}/scripts/test-names.sh")
}

///|
/// What `tide-cli <args>` answers, exit 0, as one JSON object.
async fn answered(args : Array[String]) -> Map[String, Json] {
  let (code, out, err) = tide_cli(args)
  assert_eq((code, err), (0, ""), msg=out)
  object(out)
}

///|
/// The paths of one list of an upgrade's answer, `written` or `left`, each
/// with its `why`.
fn listed(
  answer : Map[String, Json],
  list : String,
) -> Array[(String, String)] raise {
  guard answer.get(list) is Some(Array(items)) else {
    fail("no \{list}: \{Json::object(answer).stringify()}")
  }
  items.map(item => {
    guard item is Object(item) &&
      item.get("path") is Some(String(path)) &&
      item.get("why") is Some(String(why)) else {
      fail("not a file: \{item.stringify()}")
    }
    (path, why)
  })
}

///|
/// Every file under `dir` but git's, by its path, with what it holds.
async fn snapshot(dir : String) -> Map[String, String] {
  let files : Map[String, String] = Map([])
  async fn walk(rel : String) -> Unit {
    let at = if rel == "" { dir } else { "\{dir}/\{rel}" }
    for name in @fs.readdir(at, include_hidden=true, sort=true) {
      let path = if rel == "" { name } else { "\{rel}/\{name}" }
      match @fs.kind("\{dir}/\{path}") {
        Directory => if name != ".git" && name != "_build" { walk(path) }
        _ => files[path] = @fs.read_text("\{dir}/\{path}")
      }
    }
  }
  walk("")
  files
}

///|
async test "tide-cli upgrade brings a tool of an older skeleton to this one" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root)
    older(dir)
    let answer = answered(["upgrade", "--dir", dir])
    assert_eq(listed(answer, "written").map(w => w.0), [
      "\{dir}/gate.sh",
      "\{dir}/scripts/moon-path",
      "\{dir}/scripts/require-version.sh",
      "\{dir}/scripts/test-names.sh",
      "\{dir}/packaging/release.sh",
      "\{dir}/.github/workflows/release.yml",
      "\{dir}/service/service.mbt",
    ])
    assert_eq(listed(answer, "left"), [])
    for file in @skeleton.files("plans") {
      assert_eq(@fs.read_text("\{dir}/\{file.0}"), file.1, msg=file.0)
    }
    // Run again, it writes nothing more, and doctor finds no drift.
    let again = answered(["upgrade", "--dir", dir])
    assert_eq(listed(again, "written"), [])
    assert_eq(rules(doctor(dir)), [])
  })
}

///|
async test "upgrade previews a missing sendoff.toml and preserves any existing file" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root)
    let path = "\{dir}/sendoff.toml"
    let expected = @fs.read_text(path)
    @fs.remove(path)
    let preview = answered(["upgrade", "--dir", dir, "--dry-run"])
    assert_eq(listed(preview, "written").map(w => w.0), [path])
    assert_true(!@fs.exists(path))
    assert_eq(answered(["upgrade", "--dir", dir]), preview)
    assert_eq(@fs.read_text(path), expected)
    for text in ["", "needs = [\"other\"]\n# a tool's own file\n"] {
      @fs.write_text(path, text, create_mode=CreateOrTruncate)
      let again = answered(["upgrade", "--dir", dir])
      assert_eq(listed(again, "written"), [])
      assert_eq(listed(again, "left"), [])
      assert_eq(@fs.read_text(path), text)
    }
  })
}

///|
async test "tide-cli upgrade leaves a file whose header was deleted and one edited under it" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root)
    older(dir)
    own(dir, "core/core.mbt", body => body + "\n///|\nlet own : Int = 1\n")
    let edited = @fs.read_text("\{dir}/cmd/main/main.mbt") + "// edited\n"
    @fs.write_text(
      "\{dir}/cmd/main/main.mbt",
      edited,
      create_mode=CreateOrTruncate,
    )
    let before = snapshot(dir)
    // --dry-run writes nothing, and answers what upgrade would.
    let dry = answered(["upgrade", "--dir", dir, "--dry-run"])
    assert_eq(snapshot(dir), before)
    let answer = answered(["upgrade", "--dir", dir])
    assert_eq(Json::object(answer), Json::object(dry))
    assert_eq(listed(answer, "left"), [
      (
        "\{dir}/core/core.mbt",
        "its header line was deleted: it is the tool's own, never written",
      ),
      (
        "\{dir}/cmd/main/main.mbt",
        "edited under its header: the hash it records no longer holds",
      ),
    ])
    assert_eq(@fs.read_text("\{dir}/core/core.mbt"), before["core/core.mbt"])
    assert_eq(@fs.read_text("\{dir}/cmd/main/main.mbt"), edited)
    // No seed is written, however it differs from what new writes.
    @fs.write_text(
      "\{dir}/README.md",
      "# plans\n",
      create_mode=CreateOrTruncate,
    )
    assert_eq(listed(answered(["upgrade", "--dir", dir]), "written"), [])
    assert_eq(@fs.read_text("\{dir}/README.md"), "# plans\n")
  })
}

///|
async test "tide-cli add db gives a new tool its store" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root, name="x")
    let written = listed(answered(["add", "db", "--dir", dir]), "written")
    assert_true(
      written.contains(
        ("\{dir}/db/db.mbt", "missing: this skeleton writes it with `db`"),
      ),
    )
    assert_eq(written.last().map(w => w.0), Some("\{dir}/tide-cli.toml"))
    // Every file as the skeleton writes it with `db`; moon.mod importing its
    // modules, and the record holding it.
    for file in @skeleton.files("x", chosen=["db"]) {
      if file.0 != "moon.mod" && file.0 != @skeleton.record_path {
        assert_eq(@fs.read_text("\{dir}/\{file.0}"), file.1, msg=file.0)
      }
    }
    assert_true(
      @fs.read_text("\{dir}/moon.mod").contains("\"moonbitstack/moonsqlite@"),
    )
    assert_true(
      @fs.read_text("\{dir}/tide-cli.toml").contains(
        "\ncapabilities = [\"db\"]\n",
      ),
    )
    // Added once: again, it writes nothing, and doctor finds no drift.
    assert_eq(listed(answered(["add", "db", "--dir", dir]), "written"), [])
    assert_eq(rules(doctor(dir)), [])
  })
}

///|
async test "tide-cli add serve gives a new tool its server and client" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root, name="x")
    let written = listed(answered(["add", "serve", "--dir", dir]), "written")
    assert_true(
      written.contains(
        (
          "\{dir}/serve/serve.mbt",
          "missing: this skeleton writes it with `serve`",
        ),
      ),
    )
    assert_eq(written.last().map(w => w.0), Some("\{dir}/tide-cli.toml"))
    // Every file as the skeleton writes it with `serve`, which imports no
    // module: the async runtime is moonbitlang/core's.
    for file in @skeleton.files("x", chosen=["serve"]) {
      if file.0 != @skeleton.record_path {
        assert_eq(@fs.read_text("\{dir}/\{file.0}"), file.1, msg=file.0)
      }
    }
    assert_true(
      @fs.read_text("\{dir}/tide-cli.toml").contains(
        "\ncapabilities = [\"serve\"]\n",
      ),
    )
    // Added once: again, it writes nothing, and doctor finds no drift.
    assert_eq(listed(answered(["add", "serve", "--dir", dir]), "written"), [])
    assert_eq(rules(doctor(dir)), [])
  })
}

///|
async test "tide-cli add stream gives a new tool its streams, with db and serve too" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root, name="x")
    let written = listed(answered(["add", "stream", "--dir", dir]), "written")
    assert_true(
      written.contains(
        (
          "\{dir}/stream/stream.mbt",
          "missing: this skeleton writes it with `stream`",
        ),
      ),
    )
    for file in @skeleton.files("x", chosen=["stream"]) {
      if file.0 != @skeleton.record_path {
        assert_eq(@fs.read_text("\{dir}/\{file.0}"), file.1, msg=file.0)
      }
    }
    assert_eq(listed(answered(["add", "stream", "--dir", dir]), "written"), [])
    assert_eq(rules(doctor(dir)), [])
    // With a store and a server too, recorded in the order added.
    for capability in ["db", "serve"] {
      let (code, out, _) = tide_cli(["add", capability, "--dir", dir])
      assert_eq(code, 0, msg=out)
    }
    assert_true(
      @fs.read_text("\{dir}/tide-cli.toml").contains(
        "\ncapabilities = [\"stream\", \"db\", \"serve\"]\n",
      ),
    )
    assert_eq(rules(doctor(dir)), [])
  })
}

///|
async test "tide-cli add jobs gives a tool with a store its jobs" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root, name="x")
    let (code, out, _) = tide_cli(["add", "db", "--dir", dir])
    assert_eq(code, 0, msg=out)
    let written = listed(answered(["add", "jobs", "--dir", dir]), "written")
    assert_true(
      written.contains(
        (
          "\{dir}/jobs/jobs.mbt",
          "missing: this skeleton writes it with `db`, `stream`, `jobs`",
        ),
      ),
    )
    // `job follow` is a stream: `stream` comes with `jobs`.
    assert_true(
      @fs.read_text("\{dir}/tide-cli.toml").contains(
        "\ncapabilities = [\"db\", \"stream\", \"jobs\"]\n",
      ),
    )
    for file in @skeleton.files("x", chosen=["db", "stream", "jobs"]) {
      if file.0 != "moon.mod" && file.0 != @skeleton.record_path {
        assert_eq(@fs.read_text("\{dir}/\{file.0}"), file.1, msg=file.0)
      }
    }
    // The runtime imports the tool's own `db`, not tide-cli's.
    assert_true(@fs.read_text("\{dir}/jobs/moon.pkg").contains("\"x/db\""))
    assert_eq(listed(answered(["add", "jobs", "--dir", dir]), "written"), [])
    assert_eq(rules(doctor(dir)), [])
  })
}

///|
async test "tide-cli add jobs to a tool without a store adds db and stream with it and their seed and modules" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root, name="x")
    let written = listed(answered(["add", "jobs", "--dir", dir]), "written")
    assert_true(
      written.contains(
        (
          "\{dir}/core/migrations.mbt",
          "missing: the tool's own from here, which `db` starts",
        ),
      ),
    )
    assert_true(
      @fs.read_text("\{dir}/moon.mod").contains("\"moonbitstack/moonsqlite@"),
    )
    assert_true(
      @fs.read_text("\{dir}/tide-cli.toml").contains(
        "\ncapabilities = [\"db\", \"stream\", \"jobs\"]\n",
      ),
    )
    assert_eq(rules(doctor(dir)), [])
  })
}

///|
async test "tide-cli add postgres gives a new tool its store on Postgres" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root, name="x")
    let written = listed(answered(["add", "postgres", "--dir", dir]), "written")
    assert_true(
      written.contains(
        (
          "\{dir}/postgres/postgres.mbt",
          "missing: this skeleton writes it with `postgres`",
        ),
      ),
    )
    assert_true(
      written.contains(
        (
          "\{dir}/core/migrations.mbt",
          "missing: the tool's own from here, which `postgres` starts",
        ),
      ),
    )
    assert_eq(written.last().map(w => w.0), Some("\{dir}/tide-cli.toml"))
    for file in @skeleton.files("x", chosen=["postgres"]) {
      if file.0 != "moon.mod" && file.0 != @skeleton.record_path {
        assert_eq(@fs.read_text("\{dir}/\{file.0}"), file.1, msg=file.0)
      }
    }
    let moon_mod = @fs.read_text("\{dir}/moon.mod")
    assert_true(moon_mod.contains("\"moonbit-community/postgres@0.1.4\""))
    assert_true(moon_mod.contains("\"moonbitlang/async@0.22.11\""))
    assert_true(
      @fs.read_text("\{dir}/tide-cli.toml").contains(
        "\ncapabilities = [\"postgres\"]\n",
      ),
    )
    assert_eq(listed(answered(["add", "postgres", "--dir", dir]), "written"), [])
    assert_eq(rules(doctor(dir)), [])
  })
}

///|
async test "tide-cli add session gives a tool with db and serve its sessions" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root, name="x")
    for capability in ["db", "serve"] {
      let (code, out, _) = tide_cli(["add", capability, "--dir", dir])
      assert_eq(code, 0, msg=out)
    }
    let written = listed(answered(["add", "session", "--dir", dir]), "written")
    assert_true(
      written.contains(
        (
          "\{dir}/session/session.mbt",
          "missing: this skeleton writes it with `db`, `serve`, `session`",
        ),
      ),
    )
    assert_eq(written.last().map(w => w.0), Some("\{dir}/tide-cli.toml"))
    for file in @skeleton.files("x", chosen=["db", "serve", "session"]) {
      if file.0 != "moon.mod" && file.0 != @skeleton.record_path {
        assert_eq(@fs.read_text("\{dir}/\{file.0}"), file.1, msg=file.0)
      }
    }
    // The runtime imports the tool's own `db`, and `moonbitlang/x` as
    // tide-cli pins it.
    assert_true(@fs.read_text("\{dir}/session/moon.pkg").contains("\"x/db\""))
    assert_true(
      @fs.read_text("\{dir}/moon.mod").contains("\"moonbitlang/x@0.5.10\""),
    )
    assert_true(
      @fs.read_text("\{dir}/tide-cli.toml").contains(
        "\ncapabilities = [\"db\", \"serve\", \"session\"]\n",
      ),
    )
    assert_eq(listed(answered(["add", "session", "--dir", dir]), "written"), [])
    assert_eq(rules(doctor(dir)), [])
  })
}

///|
async test "tide-cli add operators gives a tool with db and serve its operators; a command added to Request without its role does not compile" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root, name="x")
    for capability in ["db", "serve"] {
      let (code, out, _) = tide_cli(["add", capability, "--dir", dir])
      assert_eq(code, 0, msg=out)
    }
    let written = listed(
      answered(["add", "operators", "--dir", dir]),
      "written",
    )
    assert_true(
      written.contains(
        (
          "\{dir}/operators/operators.mbt",
          "missing: this skeleton writes it with `db`, `serve`, `operators`",
        ),
      ),
    )
    assert_eq(written.last().map(w => w.0), Some("\{dir}/tide-cli.toml"))
    for file in @skeleton.files("x", chosen=["db", "serve", "operators"]) {
      if file.0 != "moon.mod" && file.0 != @skeleton.record_path {
        assert_eq(@fs.read_text("\{dir}/\{file.0}"), file.1, msg=file.0)
      }
    }
    // The runtime imports the tool's own `db`, and `moonbitlang/x` as
    // tide-cli pins it.
    assert_true(@fs.read_text("\{dir}/operators/moon.pkg").contains("\"x/db\""))
    assert_true(
      @fs.read_text("\{dir}/moon.mod").contains("\"moonbitlang/x@0.5.10\""),
    )
    assert_true(
      @fs.read_text("\{dir}/tide-cli.toml").contains(
        "\ncapabilities = [\"db\", \"serve\", \"operators\"]\n",
      ),
    )
    assert_eq(listed(answered(["add", "operators", "--dir", dir]), "written"), [])
    assert_eq(rules(doctor(dir)), [])
    // It compiles as written, so the refusal below is the added command.s.
    let (code, said) = checked(dir)
    assert_eq(code, 0, msg=said)
    // A command added to `Request` with no role is a partial match in
    // `Request::rule`, which the gate's `moon check --deny-warn` refuses.
    ping(dir, "  Operator(OperatorVerb)\n}")
    let core = @fs.read_text("\{dir}/core/core.mbt")
    let lines = core.split("\n").map(line => line.to_owned()).collect()
    guard lines.search("pub fn Request::rule(self : Request) -> (Role, Bool) {")
      is Some(role) else {
      fail("core/core.mbt has no Request::rule")
    }
    @fs.write_text("\{dir}/core/core.mbt", core, create_mode=CreateOrTruncate)
    let (code, said) = checked(dir)
    assert_true(code != 0, msg=said)
    // Its `match self {`, the line after its signature, counted from 1.
    assert_true(said.contains("core.mbt:\{role + 2}:3 ]"), msg=said)
    assert_true(said.contains("partial_match"), msg=said)
  })
}

///|
async test "tide-cli add support gives a tool with db and serve and session and operators its support; a command added to Request without saying whether users run it does not compile" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root, name="x")
    // Refused until it has all four: each time naming what it lacks.
    let lacking = [
      ("db", "`db`, `serve`, `session` and `operators`"),
      ("serve", "`serve`, `session` and `operators`"),
      ("session", "`session` and `operators`"),
      ("operators", "`operators`"),
    ]
    for step in lacking {
      let before = snapshot(dir)
      let (code, out, _) = tide_cli(["add", "support", "--dir", dir])
      assert_eq(code, 1)
      let answer = object(out)
      assert_eq(codes(answer), ["needs_capability"])
      assert_eq(
        answer.get("error"),
        Some(
          Json::string(
            "`add support` needs \{step.1}, which `\{dir}` has not chosen",
          ),
        ),
      )
      assert_eq(snapshot(dir), before)
      let (code, out, _) = tide_cli(["add", step.0, "--dir", dir])
      assert_eq(code, 0, msg=out)
    }
    let written = listed(answered(["add", "support", "--dir", dir]), "written")
    let chosen = ["db", "serve", "session", "operators", "support"]
    assert_true(
      written.contains(
        (
          "\{dir}/support/support.mbt",
          "missing: this skeleton writes it with `db`, `serve`, `session`, `operators`, `support`",
        ),
      ),
    )
    assert_eq(written.last().map(w => w.0), Some("\{dir}/tide-cli.toml"))
    for file in @skeleton.files("x", chosen~) {
      if file.0 != "moon.mod" && file.0 != @skeleton.record_path {
        assert_eq(@fs.read_text("\{dir}/\{file.0}"), file.1, msg=file.0)
      }
    }
    assert_true(@fs.read_text("\{dir}/support/moon.pkg").contains("\"x/db\""))
    assert_true(
      @fs.read_text("\{dir}/tide-cli.toml").contains(
        "\ncapabilities = [\"db\", \"serve\", \"session\", \"operators\", \"support\"]\n",
      ),
    )
    assert_eq(listed(answered(["add", "support", "--dir", dir]), "written"), [])
    assert_eq(rules(doctor(dir)), [])
    // It compiles as written, so the refusal below is the added command.s.
    let (code, said) = checked(dir)
    assert_eq(code, 0, msg=said)
    // A command added to `Request` without saying whether a user runs it is
    // a partial match in `Request::users`, which `--deny-warn` refuses.
    ping(dir, "  Support(SupportVerb)\n}")
    let core = @fs.read_text("\{dir}/core/core.mbt")
    let lines = core.split("\n").map(line => line.to_owned()).collect()
    guard lines.search("pub fn Request::users(self : Request) -> Bool {")
      is Some(users) else {
      fail("core/core.mbt has no Request::users")
    }
    @fs.write_text("\{dir}/core/core.mbt", core, create_mode=CreateOrTruncate)
    let (code, said) = checked(dir)
    assert_true(code != 0, msg=said)
    assert_true(said.contains("core.mbt:\{users + 2}:3 ]"), msg=said)
    assert_true(said.contains("partial_match"), msg=said)
  })
}

///|
/// The `tide-cli` commands a fix names, in order, each as its arguments,
/// `<name>` of the fix put for each `(name, value)` of `dirs`.
fn commands_of(
  fix : String,
  dirs : Array[(String, String)],
) -> Array[Array[String]] {
  let commands = []
  let parts = fix.split("`").collect()
  for i, part in parts {
    if i % 2 == 1 && part.has_prefix("tide-cli ") {
      let mut line = part[9:].to_owned()
      for dir in dirs {
        line = line.replace_all(old=dir.0, new=dir.1)
      }
      commands.push(line.split(" ").map(w => w.to_owned()).collect())
    }
  }
  commands
}

///|
/// The body of the skeleton file at `path`, its header taken away.
async fn body_at(path : String) -> String {
  let text = @fs.read_text(path)
  match @skeleton.unheaded(path, text) {
    Some((_, body)) => body
    None => text
  }
}

///|
async test "tide-cli add converge gives a new tool its conditions, and upgrade writes its runtime again and leaves the tool's own conditions" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root, name="x")
    let written = listed(answered(["add", "converge", "--dir", dir]), "written")
    let seeds = [
      "core/conditions.mbt", "service/conditions.mbt", "service/conditions_wbtest.mbt",
    ]
    for path in ["converge/converge.mbt", ..seeds] {
      assert_true(written.map(w => w.0).contains("\{dir}/\{path}"), msg=path)
    }
    for file in @skeleton.files("x", chosen=["converge"]) {
      if file.0 != "moon.mod" && file.0 != @skeleton.record_path {
        assert_eq(@fs.read_text("\{dir}/\{file.0}"), file.1, msg=file.0)
      }
    }
    assert_eq(rules(doctor(dir)), [])
    let (code, said) = checked(dir)
    assert_eq(code, 0, msg=said)
    // The tool's own conditions, and a runtime behind the skeleton's.
    let mine = []
    for path in seeds {
      let path = "\{dir}/\{path}"
      let text = @fs.read_text(path) + "\n// ours\n"
      @fs.write_text(path, text, create_mode=CreateOrTruncate)
      mine.push((path, text))
    }
    @fs.remove("\{dir}/converge/converge.mbt")
    let again = listed(answered(["upgrade", "--dir", dir]), "written")
    assert_true(again.map(w => w.0).contains("\{dir}/converge/converge.mbt"))
    for file in mine {
      assert_eq(@fs.read_text(file.0), file.1)
    }
    assert_eq(listed(answered(["upgrade", "--dir", dir]), "written"), [])
  })
}

///|
async test "tide-cli add marks the entry the tool took over as needing integration, --strict refuses writing nothing" {
  @scratch.with_dir("new", async fn(root) {
    let dir = taken_over(root)
    let before = snapshot(dir)
    // --dry-run and --strict write nothing, the record neither.
    let dry = answered(["add", "jobs", "--dir", dir, "--dry-run"])
    assert_eq(snapshot(dir), before)
    let (code, out, _) = tide_cli(["add", "jobs", "--dir", dir, "--strict"])
    assert_eq(code, 1, msg=out)
    assert_eq(codes(object(out)), ["needs_integration"])
    assert_eq(snapshot(dir), before)
    // Without --strict: written as before, the entry left, exit 0.
    let answer = answered(["add", "jobs", "--dir", dir])
    assert_eq(Json::object(answer), Json::object(dry))
    // Its runtime and db's, which it brings, with store/, which db brings;
    // and core/request.mbt, the skeleton's as the tool's was, beside the core;
    // and the words' tests, whose doctor names a store.
    let written = listed(answer, "written")
    assert_eq(written.length(), 24)
    assert_true(written.iter().any(w => w.0 == "\{dir}/core/request.mbt"))
    for path in ["store/moon.pkg", "store/store.mbt", "store/contract.mbt"] {
      assert_true(written.iter().any(w => w.0 == "\{dir}/\{path}"), msg=path)
    }
    let _ = integration_fix(answer)
    assert_eq(
      @fs.read_text("\{dir}/cmd/main/main.mbt"),
      before["cmd/main/main.mbt"],
    )
  })
}

///|
/// A tool `trial` under `root` whose `cmd/main/main.mbt` it took over, its
/// header deleted, as it was: the entry `add jobs` changes. Its directory.
async fn taken_over(root : String) -> String {
  let dir = fresh(root, name="trial")
  own(dir, "cmd/main/main.mbt", body => body)
  dir
}

///|
/// The fix of the one file `answer`, an `add`'s, left needing integration.
fn integration_fix(answer : Map[String, Json]) -> String raise {
  // core/request.mbt is left beside it, generated from the tool's manual.
  guard answer.get("left") is Some(Array([Object(left), Object(request)])) &&
    request.get("path") is Some(String(request)) &&
    request.has_suffix("/core/request.mbt") &&
    left.get("integrate") is Some(True) &&
    left.get("fix") is Some(String(fix)) else {
    fail(Json::object(answer).stringify())
  }
  fix
}

///|
/// What `moon check --deny-warn` answers on the tool at `dir`: its exit code
/// and all it printed. In a mutants run (`slimfit help mutants-scope`) no
/// warning is denied: the tool holds the mutated source of the packages it
/// copies, and a warning on it would count the mutant killed, its behaviour
/// untested. moon refuses a partial match either way.
async fn checked(dir : String) -> (Int32, String) {
  let args = ["check", "--target", "native"]
  if @env.get_env_var("SLIMFIT_MUTANT") is None {
    args.push("--deny-warn")
  }
  let check = @process.run(
    "moon",
    args,
    cwd=dir,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  (check.exit_code, check.stdout_text() + check.stderr_text())
}

///|
/// Each set of capabilities a tool is given in these tests, in the order
/// `add` takes them: none; each alone that needs no other; those `add`
/// brings or requires with one; and the most each store takes, every
/// capability on `db` and every one `postgres` allows; and `converge` beside
/// those whose sections its own are written in. Each template's
/// sections are kept or dropped by them in every way a test reads. The sets
/// that end in `operators` and in `support` alone are not here: the tests
/// that add those check them, before the command they add.
let capability_sets : Array[Array[String]] = [
  [],
  ["db"],
  ["postgres"],
  ["serve"],
  ["stream"],
  ["stream", "db", "serve"],
  ["db", "stream", "jobs"],
  ["db", "serve", "session"],
  ["db", "serve", "stream", "jobs", "session", "operators", "support"],
  ["postgres", "serve", "stream"],
  ["stream", "converge"],
  ["serve", "converge"],
  ["db", "stream", "jobs", "converge"],
  [
    "db", "serve", "stream", "jobs", "session", "operators", "support", "converge",
  ],
]

///|
async test "a tool given each set of capabilities the tests give one compiles as written, warnings denied" {
  @scratch.with_dir("new", async fn(root) {
    for i, set in capability_sets {
      let dir = fresh(root, name="t\{i}")
      for capability in set {
        let (code, out, _) = tide_cli(["add", capability, "--dir", dir])
        assert_eq(code, 0, msg="\{set.join(",")}: add \{capability}: \{out}")
      }
      let (code, said) = checked(dir)
      assert_eq(code, 0, msg="\{set.join(",")}: \{said}")
    }
  })
}

///|
async test "tide-cli add session on postgres is refused one_store, writing nothing, and its fix run as written makes a new tool with it, the first untouched" {
  @scratch.with_dir("new", async fn(root) {
    let dir = fresh(root, name="x")
    for c in ["postgres", "serve"] {
      let (code, out, _) = tide_cli(["add", c, "--dir", dir])
      assert_eq(code, 0, msg=out)
    }
    let before = snapshot(dir)
    let (code, out, _) = tide_cli(["add", "session", "--dir", dir, "--dry-run"])
    assert_eq(code, 1)
    let answer = object(out)
    assert_eq(codes(answer), ["one_store"])
    guard answer.get("faults") is Some(Array([Object(fault)])) &&
      fault.get("fix") is Some(String(fix)) else {
      fail(out)
    }
    assert_true(!fix.contains("`tide-cli add db`"), msg=fix)
    // Each command, its placeholders filled, runs in the new directory.
    let other = "\{root}/y"
    let commands = commands_of(fix, [("<name>", "y"), ("<dir>", other)])
    assert_eq(commands[0], ["new", "y", "--dir", other])
    // `new` as its files alone (`fresh`): its programs are not what this
    // test reads.
    fresh(root, name="y") |> ignore
    for command in commands[1:] {
      let (code, out, _) = tide_cli(command)
      assert_eq(code, 0, msg="\{command.join(" ")}: \{out}")
    }
    assert_true(
      @fs.read_text("\{other}/tide-cli.toml").contains(
        "capabilities = [\"db\", \"serve\", \"session\"]",
      ),
    )
    assert_eq(snapshot(dir), before)
  })
}

///|
/// Adds a variant `Ping` to the tool at `dir`'s `Request`, after `last`,
/// its last variant and the enum's end, in `core/request.mbt`, as a command
/// added to the manual and generated would.
async fn ping(dir : String, last : String) -> Unit {
  let path = "\{dir}/core/request.mbt"
  let request = @fs.read_text(path)
  guard request.contains(last) else { fail("\{path} has no `\{last}`") }
  @fs.write_text(
    path,
    request.replace(old=last, new=last.replace(old="\n}", new="\n  Ping\n}")),
    create_mode=CreateOrTruncate,
  )
}
