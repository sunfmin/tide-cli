///|
fn manual() -> @help.Help[@verbs.Command] {
  @help.Help::new("notes", text="Keeps notes.", commands=[@verbs.Note])
}

///|
/// The generated source, as committed; its one writer is this test, below.
let request_path : String = "rules/verbs/request.mbt"

///|
/// The command that writes it again.
let rewrite : String = "TIDE_CLI_REQUEST=write moon test --target native rules/verbs"

///|
async test "request.mbt is what the manual generates" {
  let generated = manual().request_source(rewrite~)
  if @env.get_env_var("TIDE_CLI_REQUEST") == Some("write") {
    @fs.write_text(request_path, generated)
  }
  let committed = @fs.read_text(request_path)
  assert_true(
    committed == generated,
    msg="\{request_path} is not what the manual generates: run `\{rewrite}`",
  )
}

///|
/// What `argv` asks, read by the parser the help describes.
fn asked(argv : Array[String]) -> Result[@verbs.Request, String] {
  let manual = manual()
  match manual.parse(argv) {
    Run(command, args) => @verbs.request(manual, command, args)
    Refused(why) => Err(why)
    Answer(text) => Err("answered help: \{text}")
  }
}

///|
/// `request` written as JSON, then read back.
fn round_trip(request : @verbs.Request) -> @verbs.Request raise {
  @json.from_json(@json.parse(ToJson::to_json(request).stringify()))
}

///|
test "each verb is its request, and its JSON is tagged, every key known" {
  @help.check(manual())
  let add = @verbs.Request::Note(Add(text="hi"), dry_run=false)
  assert_eq(asked(["note", "add", "--text", "hi"]), Ok(add))
  assert_eq(
    asked(["note", "remove", "--id", "n1", "--dry-run"]),
    Ok(Note(Remove(id="n1"), dry_run=true)),
  )
  assert_eq(
    ToJson::to_json(add).stringify(),
    "{\"command\":\"note\",\"verb\":\"add\",\"text\":\"hi\",\"dry_run\":false}",
  )
  assert_eq(round_trip(add), add)
  // A flag left out reads as false; an unknown key is refused.
  let read : @verbs.Request = @json.from_json(
    @json.parse("{\"command\":\"note\",\"verb\":\"remove\",\"id\":\"n1\"}"),
  )
  assert_eq(read, Note(Remove(id="n1"), dry_run=false))
  let unknown : Result[@verbs.Request, _] = Ok(
    @json.from_json(
      @json.parse(
        "{\"command\":\"note\",\"verb\":\"remove\",\"id\":\"n1\",\"text\":\"x\"}",
      ),
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(unknown is Err(_))
}

///|
test "a verb lacking what it takes, or unknown, or missing, is refused" {
  assert_eq(
    asked(["note", "add", "--id", "n1"]),
    Err("`notes note add` takes `--text <text>`"),
  )
  assert_eq(
    asked(["note", "remove"]),
    Err("`notes note remove` takes `--id <id>`"),
  )
  assert_eq(
    asked(["note", "drop"]),
    Err("`<verb>` takes `add`, `remove`, not `drop`; run `notes note --help`"),
  )
  assert_true(asked(["note"]) is Err(_))
}

///|
test "a request naming no command the manual has is refused, naming it and its verb" {
  let refusal = (text : String) => {
    let request : @verbs.Request = @json.from_json(@json.parse(text)) catch {
      error => return "\{error}"
    }
    "read \{ToJson::to_json(request).stringify()}"
  }
  inspect(
    refusal("{\"command\":\"note\",\"verb\":\"drop\"}"),
    content=(
      #|JsonDecodeError((, no command `note drop`))
    ),
  )
  inspect(
    refusal("{\"command\":\"walk\"}"),
    content=(
      #|JsonDecodeError((, no command `walk`))
    ),
  )
}
