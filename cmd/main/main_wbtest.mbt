///|
/// `tide-cli` built for native: the path of its binary.
async fn binary() -> String {
  let built = @process.run(
    "moon",
    ["build", "--target", "native", "cmd/main"],
    stdout=Collect,
    stderr=Collect,
  )
  let path = built
    .stdout_text()
    .split("\n")
    .filter_map(line => {
      let line = line.trim()
      if line.has_suffix("main.exe") {
        line.split(" ").to_array().last().map(path => path.to_owned())
      } else {
        None
      }
    })
  guard path.next() is Some(path) else {
    fail("`moon build` named no main.exe: \{built.stdout_text()}")
  }
  path
}

///|
/// What the real binary answers `args`: its exit code, stdout and stderr.
async fn tide_cli(args : Array[String]) -> (Int32, String, String) {
  let ran = @process.run(binary(), args, stdout=Collect, stderr=Collect, accepted_exit_code=_ => {
    true
  })
  (ran.exit_code, ran.stdout_text(), ran.stderr_text())
}

///|
async test "the binary names itself tide-cli" {
  let (code, out, err) = tide_cli(["--help"])
  assert_eq((code, err), (0, ""))
  assert_true(out.has_prefix("# `tide-cli`\n"), msg=out)
}

///|
async test "tide-cli --help answers the index, as help with no topic does" {
  let (code, out, err) = tide_cli(["--help"])
  assert_eq((code, err), (0, ""))
  assert_eq(out, @rules.manual().index())
  assert_true(
    out.contains(
      "- `tide-cli help output`: Every command prints exactly one JSON object on stdout, or a stream command one per line, the last its answer: that is the output contract.\n",
    ),
    msg=out,
  )
  assert_eq(tide_cli(["help"]).1, out)
  assert_eq(tide_cli(["-h"]).1, out)
}

///|
async test "tide-cli help all prints the whole manual" {
  let (code, out, err) = tide_cli(["help", "all"])
  assert_eq((code, err), (0, ""))
  assert_eq(out, @rules.manual().manual())
  let topics = out
    .split("\n")
    .filter(line => line.has_prefix("### `tide-cli help "))
    .map(line => line.to_owned())
    .to_array()
  assert_eq(topics.length(), @rules.topics().length())
  assert_eq(topics[0], "### `tide-cli help beliefs`")
}

///|
async test "tide-cli help <topic> answers that topic" {
  let (code, out, err) = tide_cli(["help", "words"])
  assert_eq((code, err), (0, ""))
  inspect(
    out,
    content=(
      #|# `tide-cli help words`
      #|
      #|Terms go in `GLOSSARY.md` and decisions in `docs/adr/`: see the skill `domain-modeling`.
      #|
      #|Module and interface comments: see the skill `comments-first`.
      #|
    ),
  )
}

///|
async test "tide-cli help refuses a topic that does not exist" {
  let (code, out, _) = tide_cli(["help", "release"])
  assert_eq(code, 1)
  assert_true(
    out.has_prefix("{\"error\":\"no topic `release`; topics are "),
    msg=out,
  )
}
