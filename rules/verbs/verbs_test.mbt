///|
fn manual() -> @help.Help[@verbs.Command] {
  @help.Help::new("notes", text="Keeps notes.", commands=[@verbs.Note])
}

///|
/// What `argv` asks, read by the parser the help describes.
fn asked(argv : Array[String]) -> Result[@verbs.Request, String] {
  match manual().parse(argv) {
    Run(Note, args) => @verbs.note(args)
    Refused(why) => Err(why)
    Answer(text) => Err("answered help: \{text}")
  }
}

///|
test "each verb is its request" {
  @help.check(manual())
  assert_eq(asked(["note", "add", "--text", "hi"]), Ok(Note(Add(text="hi"))))
  assert_eq(asked(["note", "remove", "--id", "n1"]), Ok(Note(Remove(id="n1"))))
}

///|
test "a verb lacking what it takes, or unknown, or missing, is refused" {
  assert_eq(
    asked(["note", "add", "--id", "n1"]),
    Err("`note add` takes `--text <text>`"),
  )
  assert_eq(asked(["note", "remove"]), Err("`note remove` takes `--id <id>`"))
  assert_eq(
    asked(["note", "drop"]),
    Err("`<verb>` takes `add`, `remove`, not `drop`"),
  )
  assert_true(asked(["note"]) is Err(_))
}
