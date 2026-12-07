///|
/// In `core`: one variant per command, its verbs an enum of their own.
#derive(Eq, Debug)
pub(all) enum Request {
  Note(NoteVerb)
}

///|
#derive(Eq, Debug)
pub(all) enum NoteVerb {
  Add(text~ : String)
  Remove(id~ : String)
}

///|
/// In `cmd/main`, as all below.
pub(all) enum Command {
  Note
}

///|
pub impl @help.Command for Command with fn help(self) {
  match self {
    Note =>
      @help.CommandHelp::new(
        "note",
        group="Run by the agent",
        text="Adds or removes a note.",
        args=[
          @help.Arg::positional("verb", help="What to do.", values=[
            ("add", "Takes `--text`."),
            ("remove", "Takes `--id`."),
          ]),
          @help.Arg::option("text", help="The note's text."),
          @help.Arg::option("id", help="The note's id."),
        ],
      )
    // …
  }
}

///|
/// `Run(Note, args)` as its `Request`, or a `usage` refusal's message.
pub fn note(args : @argparse.Matches) -> Result[Request, String] {
  match (value(args, "verb"), value(args, "text"), value(args, "id")) {
    ("add", text, _) if text != "" => Ok(Note(Add(text~)))
    ("remove", _, id) if id != "" => Ok(Note(Remove(id~)))
    ("add", _, _) => Err("`note add` takes `--text <text>`")
    _ => Err("`note remove` takes `--id <id>`")
  }
}
