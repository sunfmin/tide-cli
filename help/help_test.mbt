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
      #|tool <COMMAND>
      #|```
      #|
      #|## Commands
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
      #|tool run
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
