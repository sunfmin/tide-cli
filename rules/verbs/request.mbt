// Generated from the manual by `TIDE_CLI_REQUEST=write moon test --target native rules/verbs`: never edit it by hand.

///|
/// A command, as data: what the binary parsed, one variant per command of
/// the manual, each field declared by an argument of the command.
#derive(Eq, Debug)
pub(all) enum Request {
  /// `notes note`: Adds or removes a note.
  Note(NoteVerb, dry_run~ : Bool)
}

///|
/// The verbs of `notes note`.
#derive(Eq, Debug)
pub(all) enum NoteVerb {
  /// `notes note add`: Adds a note.
  Add(text~ : String)
  /// `notes note remove`: Removes a note.
  Remove(id~ : String)
}

///|
/// The request as JSON: its command under `command`, its verb under `verb`,
/// its fields beside them, an optional field `null` when `None`.
pub impl ToJson for Request with fn to_json(self) {
  match self {
    Note(Add(text~), dry_run~) =>
      @help.tagged(
        "note",
        [
          ("text", ToJson::to_json(text)),
          ("dry_run", ToJson::to_json(dry_run)),
        ],
        verb="add",
      )
    Note(Remove(id~), dry_run~) =>
      @help.tagged(
        "note",
        [("id", ToJson::to_json(id)), ("dry_run", ToJson::to_json(dry_run))],
        verb="remove",
      )
  }
}

///|
/// The request `json` holds, every key known: what [ToJson] writes, an
/// optional field or a flag also left out.
pub impl @json.FromJson for Request with fn from_json(json, path) {
  let fields = @help.Fields::new(json, path)
  let request : Request = match (fields.command(), fields.verb()) {
    ("note", Some("add")) =>
      Note(Add(text=fields.need("text")), dry_run=fields.or("dry_run", false))
    ("note", Some("remove")) =>
      Note(Remove(id=fields.need("id")), dry_run=fields.or("dry_run", false))
    (command, verb) => raise fields.unknown(command, verb)
  }
  fields.end()
  request
}
