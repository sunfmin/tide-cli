///|
/// `plans` built for native: the path of its binary.
async fn binary() -> String {
  let built = @process.run(
    "moon",
    ["build", "--target", "native", "examples/plans"],
    stdout=Collect,
    stderr=Collect,
  ) catch {
    error => fail(unstarted("moon", error))
  }
  let path = built
    .stdout_text()
    .split("\n")
    .filter_map(line => {
      let line = line.trim()
      if line.has_suffix("plans.exe") {
        line.split(" ").to_array().last().map(path => path.to_owned())
      } else {
        None
      }
    })
  guard path.next() is Some(path) else {
    fail("`moon build` named no plans.exe: \{built.stdout_text()}")
  }
  path
}

///|
/// Why `program` did not start, with the PATH it was looked for on.
fn unstarted(program : String, error : Error) -> String {
  let path = @env.get_env_var("PATH").unwrap_or("")
  "`\{program}` could not be run: \{error}; PATH is \{path}"
}

///|
/// What the real binary answers `args`: its exit code, stdout and stderr.
async fn plans(args : Array[String]) -> (Int32, String, String) {
  let exe = binary()
  let ran = @process.run(exe, args, stdout=Collect, stderr=Collect, accepted_exit_code=_ => {
    true
  }) catch {
    error => fail(unstarted(exe, error))
  }
  (ran.exit_code, ran.stdout_text(), ran.stderr_text())
}

///|
async test "plans --help answers the index" {
  let (code, out, err) = plans(["--help"])
  assert_eq((code, err), (0, ""))
  assert_eq(out, manual().index())
  inspect(
    out,
    content=(
      #|# `plans`
      #|
      #|Keeps plans for a team, at most 10.
      #|
      #|Every command answers in words, and in one JSON object with `--json`. Run `plans list` first.
      #|
      #|## Usage
      #|
      #|```
      #|plans [OPTIONS] <COMMAND>
      #|```
      #|
      #|## Arguments
      #|
      #|- `--store <PATH>`: Where the store is.
      #|  - Default: `./plans`
      #|  - Environment: `PLANS_STORE`
      #|- `--json`: Answer the command's one JSON object, for a program to parse, in place of words.
      #|
      #|## Commands
      #|
      #|### Run by the agent
      #|
      #|- `plans create`: Creates a plan.
      #|- `plans list`: Lists every plan.
      #|- `plans help`: Shows one topic of this manual, or all of it.
      #|
      #|### Run by the operator
      #|
      #|- `plans serve`: Serves the plans to the team.
      #|
      #|## Topics
      #|
      #|- `plans help sign-in`: Run `plans login` once; it keeps the token in the keychain.
      #|- `plans help all`: The whole manual: every command and every topic, in full.
      #|
    ),
  )
  // `-h`, and `plans help` with no topic, answer the same.
  assert_eq(plans(["-h"]).1, out)
  assert_eq(plans(["help"]).1, out)
}

///|
async test "plans <command> --help answers that command" {
  let (code, out, err) = plans(["create", "--help"])
  assert_eq((code, err), (0, ""))
  assert_eq(out, manual().command_help("create"))
  inspect(
    out,
    content=(
      #|# `plans create`
      #|
      #|Creates a plan.
      #|
      #|Answers `{"plan": "<name>"}`. It may refuse:
      #|
      #|- `name_taken`: The name is taken by another plan.
      #|- `over_limit`: There are 10 plans already: remove one first.
      #|
      #|## Usage
      #|
      #|```
      #|plans create [OPTIONS] <name>
      #|```
      #|
      #|## Arguments
      #|
      #|- `<name>`: The plan's name.
      #|- `--store <PATH>`: Where the store is.
      #|  - Default: `./plans`
      #|  - Environment: `PLANS_STORE`
      #|- `--json`: Answer the command's one JSON object, for a program to parse, in place of words.
      #|
    ),
  )
  let (_, list, _) = plans(["list", "-h"])
  inspect(
    list,
    content=(
      #|# `plans list`
      #|
      #|Lists every plan.
      #|
      #|## Usage
      #|
      #|```
      #|plans list [OPTIONS]
      #|```
      #|
      #|## Arguments
      #|
      #|- `--format <format>`: How the list is written.
      #|  - Default: `plain`
      #|  - Values:
      #|    - `plain`: The answer itself.
      #|    - `markdown`: A Markdown table.
      #|- `--store <PATH>`: Where the store is.
      #|  - Default: `./plans`
      #|  - Environment: `PLANS_STORE`
      #|- `--json`: Answer the command's one JSON object, for a program to parse, in place of words.
      #|
    ),
  )
}

///|
async test "plans help <topic> answers that topic" {
  let (code, out, err) = plans(["help", "sign-in"])
  assert_eq((code, err), (0, ""))
  inspect(
    out,
    content=(
      #|# `plans help sign-in`
      #|
      #|Run `plans login` once; it keeps the token in the keychain.
      #|
      #|Every command refuses with `not_signed_in` until then.
      #|
    ),
  )
}

///|
async test "plans help all answers the whole manual" {
  let (code, out, err) = plans(["help", "all"])
  assert_eq((code, err), (0, ""))
  assert_eq(out, manual().manual())
  let headings = out
    .split("\n")
    .filter(line => line.has_prefix("#"))
    .map(line => line.to_owned())
    .to_array()
  inspect(
    headings.join("\n"),
    content=(
      #|# `plans`
      #|## Usage
      #|## Arguments
      #|## Commands
      #|### Run by the agent
      #|#### `plans create`
      #|##### Usage
      #|##### Arguments
      #|#### `plans list`
      #|##### Usage
      #|##### Arguments
      #|#### `plans help`
      #|##### Usage
      #|##### Arguments
      #|### Run by the operator
      #|#### `plans serve`
      #|##### Usage
      #|##### Arguments
      #|## Topics
      #|### `plans help sign-in`
    ),
  )
}

///|
/// The one JSON object `out` holds, its trailing newline the only other text.
fn one_object(out : String) -> Map[String, Json] raise {
  guard out.has_suffix("\n") && !out.trim_end(chars="\n").contains("\n") else {
    fail("not one line: \{out}")
  }
  match @json.parse(out) {
    Object(object) => object
    _ => fail("not one JSON object: \{out}")
  }
}

///|
async test "a refusal is an error line and exit 1, and with --json one JSON object" {
  for
    args in [
      ["create", "inbox"],
      ["nosuch"],
      ["list", "--format", "xml"],
      ["help", "nope"],
      [],
    ] {
    let (code, out, err) = plans(["--json", ..args])
    assert_eq((code, err), (1, ""))
    let object = one_object(out)
    assert_eq(object.keys().to_array(), ["error"])
    guard object["error"] is String(error) else { fail(out) }
    assert_eq(plans(args), (1, "error: \{error}\n", ""))
  }
  let (_, out, _) = plans(["create", "inbox", "--json"])
  assert_eq(
    one_object(out)["error"],
    Json::string("name_taken: the name `inbox` is taken by another plan"),
  )
}

///|
async test "an answer is words and exit 0, and with --json one JSON object" {
  assert_eq(
    plans(["list", "--store", "/s"]),
    (0, "store: /s\nplans:\n  - inbox\n", ""),
  )
  assert_eq(plans(["serve"]), (0, "serving: true\n", ""))
  let (code, out, err) = plans(["list", "--store", "/s", "--json"])
  assert_eq((code, err), (0, ""))
  inspect(
    Json::object(one_object(out)).stringify(),
    content=(
      #|{"store":"/s","plans":["inbox"]}
    ),
  )
}

///|
async test "a broken pipe is a quiet end" {
  let (reader, writer) = @process.read_from_process()
  reader.close()
  let ran = @process.run(
    binary(),
    ["help", "all"],
    stdout=Shared(writer),
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  assert_eq((ran.exit_code, ran.stderr_text()), (broken_pipe_exit, ""))
}

///|
test "the manual is whole" {
  @help.check(manual())
}

///|
/// A tool whose one command lacks help.
enum Lacking {
  Create
}

///|
impl @help.Command for Lacking with fn help(_) {
  @help.CommandHelp::new("create", group=by_the_agent, text="")
}

///|
test "check fails on a command lacking help" {
  let lacking = @help.Help::new("plans", text="Keeps plans.", commands=[
    Lacking::Create,
  ])
  let faults = try @help.check(lacking) catch {
    Faults(faults) => faults
  } noraise {
    _ => fail("check passed a command without help")
  }
  assert_eq(faults, ["`plans create` has no help"])
}

///|
/// How the binary ends once its write met a closed reader: SIGPIPE (13)
/// ended it, which `run` answers negated.
#cfg(not(platform="windows"))
let broken_pipe_exit : Int32 = -13

///|
/// How the binary ends once its write met a closed reader: Windows has no
/// SIGPIPE, so the write fails unsaid and the binary ends as it would have.
#cfg(platform="windows")
let broken_pipe_exit : Int32 = 0
