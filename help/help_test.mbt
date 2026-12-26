///|
enum Tool {
  Run
}

///|
impl @help.Command for Tool with fn help(_) {
  @help.CommandHelp::new(
    "run",
    group="Run by the agent",
    text=(
      #|Runs it.
      #|
      #|## Notes
      #|
      #|```
      #|# not a heading
      #|```
    ),
  )
}

///|
enum Code {
  Plain
  Silent
}

///|
impl @help.Table for Code with fn code(self) {
  match self {
    Plain => "plain"
    Silent => "silent"
  }
}

///|
impl @help.Table for Code with fn help(self) {
  match self {
    Plain => "Refused, at most {const:MAX}."
    Silent => ""
  }
}

///|
fn tool(text : String) -> @help.Help[Tool] {
  @help.Help::new("tool", text~, commands=[Run]).constant("MAX", 3)
}

///|
/// The faults `check` finds in `help`.
fn faults(help : @help.Help[Tool]) -> Array[String] {
  try @help.check(help) catch {
    Faults(faults) => faults
  } noraise {
    _ => []
  }
}

///|
test "a whole manual passes, a table's constants expanded" {
  let help = @help.Help::new("tool", text="Does it. {table:codes}", commands=[
      Run,
    ])
    .table("codes", [Code::Plain])
    .constant("MAX", 3)
  @help.check(help)
  inspect(
    help.manual(),
    content=(
      #|# `tool`
      #|
      #|Does it. - `plain`: Refused, at most 3.
      #|
      #|## Usage
      #|
      #|```
      #|tool [OPTIONS] <COMMAND>
      #|```
      #|
      #|## Arguments
      #|
      #|- `--json`: Answer the command's one JSON object, for a program to parse, in place of words.
      #|
      #|## Commands
      #|
      #|Each command takes the arguments of `tool` above too; they are not repeated under it.
      #|
      #|### Run by the agent
      #|
      #|#### `tool run`
      #|
      #|Runs it.
      #|
      #|##### Notes
      #|
      #|```
      #|# not a heading
      #|```
      #|
      #|##### Usage
      #|
      #|```
      #|tool run [OPTIONS]
      #|```
      #|
    ),
  )
}

///|
test "check fails on a refusal code without help" {
  assert_eq(
    faults(tool("Does it.").table("codes", [Code::Plain, Code::Silent])),
    ["the code `silent` has no help"],
  )
}

///|
test "check fails on a link to no topic" {
  assert_eq(
    faults(
      tool("See [it](help:nowhere).").topic(
        @help.Topic::new("there", "It is there."),
      ),
    ),
    ["`tool`: the link `help:nowhere` names no topic; topics are `there`"],
  )
}

///|
test "check fails on a topic without help, named all, or named twice" {
  let help = tool("Does it.")
    .topic(@help.Topic::new("empty", ""))
    .topic(@help.Topic::new("all", "The rest."))
    .topic(@help.Topic::new("all", "The rest."))
  assert_eq(faults(help), [
    "topic `empty` does not open with a sentence", "a topic is named `all`, which `tool help all` answers with the whole manual",
    "a topic is named `all`, which `tool help all` answers with the whole manual",
    "two topics are named `all`",
  ])
}

///|
test "check fails on a placeholder naming nothing and a title heading" {
  assert_eq(faults(tool("# Title\n\nUses {const:MIN} and {table:none}.")), [
    "`tool`: `{const:MIN}` names no constant; registered are `MAX`", "`tool`: `{table:none}` names no table; registered are none",
    "`tool`: a `#` heading; the manual writes the title, start sections at `##`",
  ])
}

///|
test "check fails on a heading the manual would move past ######" {
  let help = tool("Does it.").topic(
    @help.Topic::new("deep", "It is deep.\n\n##### Five\n\n###### Six"),
  )
  assert_eq(faults(help), [
    "topic `deep`: the heading `##### Five` would sit past `######` in the manual",
    "topic `deep`: the heading `###### Six` would sit past `######` in the manual",
  ])
}

///|
test "a topic's line in the index is its first sentence" {
  let help = tool("Does it.").topic(
    @help.Topic::new("sign-in", "Run `a.b` once. Then go on.\n\nMore."),
  )
  let index = help.index()
  assert_true(
    index.contains("- `tool help sign-in`: Run `a.b` once.\n"),
    msg=index,
  )
  assert_eq(
    help.reference(@help.Topic::new("sign-in", "")),
    "tool help sign-in",
  )
}

///|
test "parse refuses an unknown command and answers --help" {
  let help = tool("Does it.")
  assert_true(help.parse(["run", "--help"]) is Answer(_))
  guard help.parse(["walk"]) is Refused(why) else { fail("walk ran") }
  inspect(
    why,
    content="unexpected value 'walk' found; no more were expected; run `tool --help`",
  )
  assert_true(help.parse(["run"]) is Run(Run, _))
}

///|
test "a refusal of a named command points at that command's --help" {
  let help = tool("Does it.")
  guard help.parse(["run", "--bogus"]) is Refused(why) else {
    fail("--bogus ran")
  }
  inspect(
    why,
    content="unexpected argument '--bogus' found; run `tool run --help`",
  )
  assert_eq(help.command_named(["run", "--bogus"]), Some("run"))
  assert_eq(help.command_named(["--", "run"]), None)
  assert_eq(help.command_named(["walk"]), None)
}

///|
/// A tool with verbs, and a command the server does not answer.
enum Verbs {
  Store
  Local
}

///|
impl @help.Command for Verbs with fn help(self) {
  match self {
    Store =>
      @help.CommandHelp::new(
        "store",
        group="Run by the agent",
        text="Answers the store.\n\nMore.",
        args=[
          @help.Arg::positional("verb", help="What of it.", values=[
            ("export", "All of it."),
            ("count", "How many."),
          ]),
        ],
      )
    Local =>
      @help.CommandHelp::new("local", group="Run by the agent", text="Here.")
  }
}

///|
/// A tool whose shared option is beside `--json`, with a command that has an
/// argument of its own, `store`, and one that has none, `local`.
fn sharing() -> @help.Help[Verbs] {
  @help.Help::new(
    "tool",
    text="Does it.",
    args=[@help.Arg::option("db", help="The database.", env="TOOL_DB")],
    commands=[Store, Local],
  )
}

///|
test "the whole manual lists the shared arguments once, on the tool's page" {
  let manual = sharing().manual()
  for item in ["- `--db <db>`", "Environment: `TOOL_DB`", "- `--json`"] {
    assert_eq(manual.split(item).count(), 2, msg="\{item} in \{manual}")
  }
  guard manual.split_once("\n## Commands\n") is Some((_, commands)) else {
    fail(manual)
  }
  inspect(
    commands,
    content=(
      #|
      #|Each command takes the arguments of `tool` above too; they are not repeated under it.
      #|
      #|### Run by the agent
      #|
      #|#### `tool store`
      #|
      #|Answers the store.
      #|
      #|More.
      #|
      #|##### Usage
      #|
      #|```
      #|tool store [OPTIONS] <verb>
      #|```
      #|
      #|##### Arguments
      #|
      #|- `<verb>`: What of it.
      #|  - Values:
      #|    - `export`: All of it.
      #|    - `count`: How many.
      #|
      #|#### `tool local`
      #|
      #|Here.
      #|
      #|##### Usage
      #|
      #|```
      #|tool local [OPTIONS]
      #|```
      #|
    ),
  )
}

///|
test "a command's own page lists the shared arguments after its own" {
  inspect(
    sharing().command_help("local"),
    content=(
      #|# `tool local`
      #|
      #|Here.
      #|
      #|## Usage
      #|
      #|```
      #|tool local [OPTIONS]
      #|```
      #|
      #|## Arguments
      #|
      #|- `--db <db>`: The database.
      #|  - Environment: `TOOL_DB`
      #|- `--json`: Answer the command's one JSON object, for a program to parse, in place of words.
      #|
    ),
  )
}

///|
test "paths: one per command a server answers and one per verb each with its line" {
  let help = @help.Help::new("tool", text="Does it.", commands=[Run])
  assert_eq(help.paths(served=_ => true).map(p => (p.1, p.2)), [
    ("/run", "Runs it."),
  ])
  let verbs = @help.Help::new("tool", text="Does it.", commands=[Store, Local])
  assert_eq(verbs.paths(served=c => c is Store).map(p => (p.1, p.2)), [
    ("/store/export", "Answers the store."),
    ("/store/count", "Answers the store."),
  ])
  // A command added to the manual has its path with no other edit.
  assert_eq(verbs.paths(served=_ => true).map(p => p.1), [
    "/store/export", "/store/count", "/local",
  ])
}

///|
test "parse refuses a verb its positional does not list" {
  let help = @help.Help::new("tool", text="Does it.", commands=[Store])
  assert_true(help.parse(["store", "count"]) is Run(Store, _))
  guard help.parse(["store", "drop"]) is Refused(why) else { fail("drop ran") }
  inspect(
    why,
    content="`<verb>` takes `export`, `count`, not `drop`; run `tool store --help`",
  )
}

///|
enum Streamed {
  Tail
}

///|
impl @help.Command for Streamed with fn help(_) {
  @help.CommandHelp::new(
    "tail",
    group="Run by the agent",
    text="Follows it.",
    stream=true,
  )
}

///|
test "a stream's page says it is one, and its help answers so" {
  let help = @help.Help::new("tool", text="Does it.", commands=[Tail])
  let page = help.command_help("tail")
  assert_true(page.contains("Follows it.\n\nA stream: it prints"), msg=page)
  assert_true(@help.Command::help(Tail).stream())
  assert_true(!@help.Command::help(Tool::Run).stream())
}

///|
/// A command with an option given any number of times, one of them with
/// listed values, and an option given once.
enum Repeated {
  Replay
}

///|
impl @help.Command for Repeated with fn help(_) {
  @help.CommandHelp::new(
    "replay",
    group="Run by the agent",
    text="Replays flows.",
    args=[
      @help.Arg::option("flow", help="A flow to replay.", repeatable=true),
      @help.Arg::option("on", help="Where.", repeatable=true, values=[
        ("ios", "A phone."),
        ("web", "A browser."),
      ]),
      @help.Arg::option("seed", help="The seed."),
    ],
  )
}

///|
/// What `replay <argv>` is read as.
fn replay(argv : Array[String]) -> @help.Parsed[Repeated] {
  @help.Help::new("tool", text="Does it.", commands=[Replay]).parse(
    ["replay"] + argv,
  )
}

///|
test "a repeatable option answers every value in the order given" {
  for flows in ([[], ["b"], ["b", "a", "b"]] : Array[Array[String]]) {
    let argv = []
    for flow in flows {
      argv.push("--flow")
      argv.push(flow)
    }
    guard replay(argv) is Run(Replay, args) else {
      fail("refused: \{argv.join(" ")}")
    }
    assert_eq(args.values.get("flow").unwrap_or([]), flows)
  }
}

///|
test "an option not repeatable is refused when given twice" {
  guard replay(["--seed", "1", "--seed", "2"]) is Refused(why) else {
    fail("seed was taken twice")
  }
  inspect(
    why,
    content="argument '--seed' cannot be used multiple times; run `tool replay --help`",
  )
}

///|
test "a repeatable option with values refuses a bad one in second place" {
  assert_true(replay(["--on", "ios", "--on", "web"]) is Run(Replay, _))
  guard replay(["--on", "ios", "--on", "tv"]) is Refused(why) else {
    fail("tv was taken")
  }
  inspect(
    why,
    content="`--on` takes `ios`, `web`, not `tv`; run `tool replay --help`",
  )
}

///|
test "a command's --help marks only its repeatable options" {
  guard replay(["--help"]) is Answer(page) else { fail("no help") }
  assert_true(
    page.has_suffix(
      (
        #|- `--flow <flow>`: A flow to replay.
        #|  - Repeatable: give it once per value
        #|- `--on <on>`: Where.
        #|  - Repeatable: give it once per value
        #|  - Values:
        #|    - `ios`: A phone.
        #|    - `web`: A browser.
        #|- `--seed <seed>`: The seed.
        #|- `--json`: Answer the command's one JSON object, for a program to parse, in place of words.
        #|
      ),
    ),
    msg=page,
  )
}

///|
/// A table of one value whose help runs over several lines, a blank among them.
enum Long {
  Long
}

///|
impl @help.Table for Long with fn code(_) {
  "long"
}

///|
impl @help.Table for Long with fn help(_) {
  "First line.\n\nAfter a blank one."
}

///|
test "a table's help over several lines stays inside its item, blank lines bare" {
  assert_eq(
    @help.table_markdown([Long]),
    "- `long`: First line.\n\n  After a blank one.\n",
  )
}

///|
test "faults show one to a line" {
  assert_eq(Show::to_string(@help.Faults(["one", "two"])), "one\ntwo")
}

///|
test "a command without verbs is its variant alone, with no verb enum" {
  let source = tool("Does it.").request_source(rewrite="rewrite")
  inspect(
    source,
    content=(
      #|// Generated from the manual by `rewrite`: never edit it by hand.
      #|
      #|///|
      #|/// A command, as data: what the binary parsed, one variant per command of
      #|/// the manual, each field declared by an argument of the command.
      #|#derive(Eq, Debug)
      #|pub(all) enum Request {
      #|  /// `run`, as `--help` says.
      #|  Run
      #|}
      #|
      #|///|
      #|/// The request as JSON: its command under `command`, its verb under `verb`,
      #|/// its fields beside them, an optional field `null` when `None`.
      #|pub impl ToJson for Request with fn to_json(self) {
      #|  match self {
      #|    Run => @help.tagged("run", [])
      #|  }
      #|}
      #|
      #|///|
      #|/// The request `json` holds, every key known: what [ToJson] writes, an
      #|/// optional field or a flag also left out.
      #|pub impl @json.FromJson for Request with fn from_json(json, path) {
      #|  let fields = @help.Fields::new(json, path)
      #|  let request : Request = match (fields.command(), fields.verb()) {
      #|    ("run", None) => Run
      #|    (command, verb) => raise fields.unknown(command, verb)
      #|  }
      #|  fields.end()
      #|  request
      #|}
      #|
    ),
  )
}

///|
/// A command whose fields are a repeatable option's, an option's that may be
/// left out, and two whole numbers, one with a default.
enum Fielded {
  Watch
}

///|
impl @help.Command for Fielded with fn help(_) {
  @help.CommandHelp::new("watch", group="Run by the agent", text="Watches.", args=[
    @help.Arg::option(
      "port",
      help="A port to watch.",
      repeatable=true,
      field=List(Whole),
    ),
    @help.Arg::option("user", help="Whose.", field=Optional(Text)),
    @help.Arg::option("limit", help="At most.", default="20", field=Whole),
  ])
}

///|
/// The `Request`'s JSON `watch <argv>` asks, or why it is refused.
fn watch(argv : Array[String]) -> Result[String, String] {
  let help = @help.Help::new("tool", text="Does it.", commands=[Watch])
  match help.parse(["watch"] + argv) {
    Run(command, args) =>
      help.request(command, args).map(json => json.stringify())
    Refused(why) => Err(why)
    Answer(page) => Err(page)
  }
}

///|
test "a List field is every value in the order given, or the refusal of a bad one" {
  assert_eq(
    watch(["--port", "9", "--port", "8"]),
    Ok("{\"command\":\"watch\",\"port\":[9,8],\"user\":null,\"limit\":20}"),
  )
  assert_eq(
    watch([]),
    Ok("{\"command\":\"watch\",\"port\":[],\"user\":null,\"limit\":20}"),
  )
  assert_eq(
    watch(["--port", "9", "--port", "x"]),
    Err("`--port` is a whole number, not `x`"),
  )
}

///|
/// A request read as the generated `FromJson` reads one, its only field
/// optional.
struct Owned {
  user : String?
}

///|
impl @json.FromJson for Owned with fn from_json(json, path) {
  let fields = @help.Fields::new(json, path)
  let owned : Owned = { user: fields.optional("user"), }
  fields.end()
  owned
}

///|
test "an optional field reads as None when null or left out, else as its value" {
  let user = (text : String) => {
    let owned : Owned = @json.from_json(@json.parse(text))
    owned.user
  }
  assert_eq(user("{}"), None)
  assert_eq(user("{\"user\":null}"), None)
  assert_eq(user("{\"user\":\"u1\"}"), Some("u1"))
}

///|
test "a Whole field is the number given, anything else refused naming its option" {
  assert_eq(
    watch(["--limit", "5"]),
    Ok("{\"command\":\"watch\",\"port\":[],\"user\":null,\"limit\":5}"),
  )
  for text in ["five", "5.5", "99999999999"] {
    assert_eq(
      watch(["--limit", text]),
      Err("`--limit` is a whole number, not `\{text}`"),
    )
  }
}

///|
/// A command, no request, whose arguments declare fields as no request's
/// may: a flag's field not `Switch`, a `List` field of an option not
/// repeatable, and a field under the key `verb`.
enum Misfielded {
  Show
}

///|
impl @help.Command for Misfielded with fn help(_) {
  @help.CommandHelp::new(
    "show",
    group="Run by the agent",
    text="Shows.",
    request=false,
    args=[
      @help.Arg::flag("all", help="Every one.", field=Text),
      @help.Arg::option("id", help="Which.", field=List(Whole)),
      @help.Arg::option("as", help="As what.", key="verb", field=Text),
    ],
  )
}

///|
test "check fails on a field of no request, a flag's not Switch, a List not repeatable and a key `verb`" {
  let help = @help.Help::new("tool", text="Does it.", commands=[
    Misfielded::Show,
  ])
  let faults = try @help.check(help) catch {
    Faults(faults) => faults
  } noraise {
    _ => []
  }
  assert_eq(faults, [
    "`--all` of `tool show` declares a field, and the command is no request", "`--all` of `tool show`: a flag's field, and only a flag's, is `Switch`",
    "`--id <id>` of `tool show` declares a field, and the command is no request",
    "`--id <id>` of `tool show`: a `List` field is a repeatable option's", "`--as <as>` of `tool show` declares a field, and the command is no request",
    "`--as <as>` of `tool show`: its key `verb` is the request's tag",
  ])
}

///|
/// A command with verbs `add`, `drop` and `list`, whose fields share keys:
/// `--name` for `add` and `--title` for `drop`, apart; `--user` for `add`
/// and `--owner` for `add` and `list`, a verb in common; `--limit` beside
/// every verb and `--most` for `list`.
enum Keyed {
  Item
}

///|
impl @help.Command for Keyed with fn help(_) {
  @help.CommandHelp::new("item", group="Run by the agent", text="Items.", args=[
    @help.Arg::positional("verb", help="What to do.", values=[
      ("add", "Adds one."),
      ("drop", "Drops one."),
      ("list", "Lists them."),
    ]),
    @help.Arg::option("name", help="Its name.", field=Text, verbs=["add"]),
    @help.Arg::option("title", help="Its title.", key="name", field=Text, verbs=[
      "drop",
    ]),
    @help.Arg::option("user", help="Whose.", field=Text, verbs=["add"]),
    @help.Arg::option("owner", help="Whose.", key="user", field=Text, verbs=[
      "add", "list",
    ]),
    @help.Arg::option("limit", help="At most.", field=Whole),
    @help.Arg::option("most", help="At most.", key="limit", field=Whole, verbs=[
      "list",
    ]),
  ])
}

///|
test "check fails on two fields of one key that a verb takes both, not on two for verbs apart" {
  let help = @help.Help::new("tool", text="Does it.", commands=[Keyed::Item])
  let faults = try @help.check(help) catch {
    Faults(faults) => faults
  } noraise {
    _ => []
  }
  assert_eq(faults, [
    "`--owner <owner>` of `tool item`: a second field `user`", "`--most <most>` of `tool item`: a second field `limit`",
  ])
}

///|
/// A command whose fields are of every type a field's MoonBit type is
/// written from: a table's code, a list and an optional.
enum Typed {
  Pick
}

///|
impl @help.Command for Typed with fn help(_) {
  @help.CommandHelp::new("pick", group="Run by the agent", text="Picks.", args=[
    @help.Arg::option("code", help="Which code.", field=Code("Code")),
    @help.Arg::option(
      "port",
      help="A port.",
      repeatable=true,
      field=List(Optional(Whole)),
    ),
    @help.Arg::option("user", help="Whose.", field=Optional(Text)),
  ])
}

///|
test "a field's MoonBit type is its table's name, Array of a list's and ? after an optional's" {
  let help = @help.Help::new("tool", text="Does it.", commands=[Typed::Pick])
  let source = help.request_source(rewrite="rewrite")
  let variant = source
    .split("\n")
    .filter(line => line.has_prefix("  Pick("))
    .map(line => line.to_owned())
    .collect()
  assert_eq(variant, [
    "  Pick(code~ : Code, port~ : Array[Int32?], user~ : String?)",
  ])
}

///|
test "an optional field's JSON is its value, or null, never MoonBit's array" {
  assert_eq(@help.nullable(Some(4)), Json::number(4))
  assert_eq(@help.nullable(Some("u1")), Json::string("u1"))
  assert_eq(@help.nullable((None : Int32?)), Json::null())
}

///|
test "--help alone answers the index, or the refusal naming the manual's faults" {
  let help = tool("Does it.")
  guard help.parse(["--help"]) is Answer(page) else { fail("no index") }
  assert_eq(page, help.index())
  guard tool("See [it](help:nowhere).").parse(["-h"]) is Refused(why) else {
    fail("a faulty manual answered")
  }
  inspect(
    why,
    content=(
      #|`tool`: the link `help:nowhere` names no topic; topics are none
    ),
  )
}

///|
/// A command whose options have defaults: a whole number's and a text's.
enum Defaulted {
  List
}

///|
impl @help.Command for Defaulted with fn help(_) {
  @help.CommandHelp::new("list", group="Run by the agent", text="Lists.", args=[
    @help.Arg::option("limit", help="At most.", default="20", field=Whole),
    @help.Arg::option("sort", help="By what.", default="name", field=Text),
  ])
}

///|
test "a field's default is read as written: a whole number bare, a text quoted" {
  let source = @help.Help::new("tool", text="Does it.", commands=[List]).request_source(
    rewrite="rewrite",
  )
  let read = source
    .split("\n")
    .filter(line => line.contains("fields.or("))
    .map(line => line.trim().to_owned())
    .collect()
  inspect(
    read.join("\n"),
    content=(
      #|List(limit=fields.or("limit", 20), sort=fields.or("sort", "name"))
    ),
  )
}

///|
/// A command of each way of answering: in words, a store's export, a stream.
enum Answering {
  Show
  Export
  Follow
}

///|
impl @help.Command for Answering with fn help(self) {
  let group = "Run by the agent"
  match self {
    Show =>
      @help.CommandHelp::new("show", group~, text="Shows.", args=[
        @help.Arg::option("text", help="What."),
      ])
    Export =>
      @help.CommandHelp::new("export", group~, text="Exports.", json=true)
    Follow =>
      @help.CommandHelp::new("follow", group~, text="Follows.", stream=true)
  }
}

///|
test "--json asks for JSON before or after the command, and a stream or an export answers it always" {
  let help = @help.Help::new("tool", text="Does it.", commands=[
    Answering::Show,
    Export,
    Follow,
  ])
  @help.check(help)
  for
    asked in [
      (["show"], false),
      (["show", "--json"], true),
      (["--json", "show"], true),
      (["export"], true),
      (["follow"], true),
      // A value named as a command is no command.
      (["show", "--text", "export"], false),
      // Refused, it is said as its command answers.
      (["show", "--bogus"], false),
      (["show", "--bogus", "--json"], true),
      (["export", "--bogus"], true),
      (["nosuch"], false),
      (["show", "--", "--json"], false),
      ([], false),
    ] {
    assert_eq((asked.0, help.json(asked.0)), asked)
  }
  assert_true(
    help
    .index()
    .contains(
      "in place of words. These answer JSON with or without it: `export`, `follow`.",
    ),
  )
}

///|
/// A command that declares `--json` itself.
enum ByHand {
  Dump
}

///|
impl @help.Command for ByHand with fn help(_) {
  @help.CommandHelp::new("dump", group="Run by the agent", text="Dumps.", args=[
    @help.Arg::flag("json", help="As JSON."),
  ])
}

///|
test "a --json declared by hand still parses, once, and check refuses it" {
  let help = @help.Help::new("tool", text="Does it.", commands=[Dump])
  assert_true(help.parse(["dump", "--json"]) is Run(Dump, _))
  assert_true(help.json(["dump", "--json"]))
  assert_eq(help.command_help("dump").split("- `--json`").count(), 2)
  let faults = try @help.check(help) catch {
    Faults(faults) => faults
  } noraise {
    _ => []
  }
  assert_eq(faults, [
    "`--json` of `tool` is declared by hand: it is the help library's shared flag, so remove the declaration and read it with `Help::json`",
  ])
}

///|
test "the whole manual of a tool that shares no argument names none as shared" {
  let manual = @help.Help::new("tool", text="Does it.", commands=[Dump]).manual()
  assert_true(
    manual.contains("\n## Commands\n\n### Run by the agent\n"),
    msg=manual,
  )
}
