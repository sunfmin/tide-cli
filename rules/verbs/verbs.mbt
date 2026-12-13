///|
/// In `cmd/main`: each command answering its help, each argument of a
/// request declaring its field. `core/request.mbt` is generated from it.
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
            ("add", "Adds a note."),
            ("remove", "Removes a note."),
          ]),
          @help.Arg::option(
            "text",
            help="For `add`, the note's text.",
            field=Text,
            verbs=["add"],
          ),
          @help.Arg::option(
            "id",
            help="For `remove`, the note's id.",
            field=Text,
            verbs=["remove"],
          ),
          @help.Arg::flag(
            "dry-run",
            help="Answer what it would do, and do nothing.",
            field=Switch,
          ),
        ],
      )
    // …
  }
}

///|
/// `Run(command, args)` as its `Request`, or a `usage` refusal's message:
/// one function for every command, the manual reading each field.
pub fn request(
  manual : @help.Help[Command],
  command : Command,
  args : @argparse.Matches,
) -> Result[Request, String] {
  match manual.request(command, args) {
    Ok(json) => Ok(@json.from_json(json)) catch { error => Err("\{error}") }
    Err(why) => Err(why)
  }
}
