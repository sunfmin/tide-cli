///|
/// Where a file of a tool stands against this tide-cli's skeleton, as
/// `upgrade`, `add` and `doctor` all read it.
#derive(Eq, Debug)
pub(all) enum State {
  /// As this skeleton writes it.
  Current
  /// This skeleton writes it, and the tool has none.
  Missing
  /// Headed as the skeleton's, its hash holding, not what this skeleton
  /// writes: the skeleton whose version it holds wrote it.
  Outdated(Int32)
  /// Headed as the skeleton's and edited under its header: the hash it
  /// records no longer holds.
  Edited
  /// A file this skeleton writes, its header deleted: the tool's own.
  Owned
  /// Headed as the skeleton's, its hash holding, a file of a capability the
  /// record does not record.
  Unrecorded
  /// Headed as the skeleton's, its hash holding, and this skeleton writes
  /// no such file.
  Unwritten
}

///|
/// One file of a tool, where it stands, what that is in a sentence and the
/// line that fixes it.
#derive(Eq, Debug)
pub(all) struct Status {
  path : String
  state : State
  finding : String
  fix : String
}

///|
/// A tool as its record has it, read once: its name, the capabilities it
/// chose, and whether it has a record at all.
priv struct Tool {
  name : String
  chosen : Array[String]
  recorded : Bool
}

///|
/// The tool whose files are `files`: its record's name, else, with no
/// record or no name in it, the last part of `moon.mod`'s module, as `new`
/// wrote it.
fn reading(files : Map[String, String]) -> Tool {
  let record = files.get(record_path)
  let named = record.bind(r => recorded(r, "name")).unwrap_or("")
  let name = if named != "" {
    named
  } else {
    let modname = module_name(files)
    match modname.rev_find("/") {
      Some(i) => modname[i + 1:].to_owned()
      None => modname
    }
  }
  { name, chosen: chosen(files), recorded: record is Some(_), }
}

///|
/// The tool's name: its record's, else its module's last part.
pub fn name(files : Map[String, String]) -> String {
  reading(files).name
}

///|
/// The tool's module, as `moon.mod` names it; empty without one.
pub fn module_name(files : Map[String, String]) -> String {
  guard files.get("moon.mod") is Some(text) else { return "" }
  for line in text.split("\n") {
    let line = line.trim()
    if line.has_prefix("name") && line.find("\"") is Some(open) {
      let rest = line[open + 1:]
      if rest.find("\"") is Some(close) {
        return rest[:close].to_owned()
      }
    }
  }
  ""
}

///|
/// Each file of the skeleton's of the tool whose files are `files`, with
/// the capabilities its record holds, by path: every skeleton file this
/// skeleton writes for it, and every other file headed as the skeleton's.
pub fn statuses(files : Map[String, String]) -> Array[Status] {
  let tool = reading(files)
  let expected = filled(tool.name, tool.chosen)
  let paths = files.keys().collect()
  for f in expected {
    if f.2 is Skeleton && !files.contains(f.0) {
      paths.push(f.0)
    }
  }
  paths.sort()
  paths.filter_map(path => {
    let fresh = match expected.iter().find_first(f => f.0 == path) {
      Some((_, fresh, Skeleton)) => Some(fresh)
      Some(_) => return None
      None => None
    }
    status(tool, tool.chosen, path, files.get(path), fresh~)
  })
}

///|
/// How to make a file headed as the skeleton's the tool's own.
let owning : String = "make it the tool's own by deleting its header line"

///|
/// The status of the file at `path` of `tool` with the capabilities
/// `chosen`, which holds `text`, `None` where the tool has none: `fresh`
/// where this skeleton writes it so, `None` where it writes no such file.
/// `None` for a file neither written by the skeleton nor headed as its.
fn status(
  tool : Tool,
  chosen : Array[String],
  path : String,
  text : String?,
  fresh~ : String?,
) -> Status? {
  let compare = () => {
    where_written(
      tool.name,
      path,
      recorded=if tool.recorded { Some(chosen) } else { None },
    )
  }
  let found = (state : State, finding : String, fix : String) => {
    Some({ path, state, finding, fix, })
  }
  guard text is Some(text) else {
    return found(
      Missing,
      "`\{path}` is missing: this skeleton writes it",
      "run `tide-cli upgrade`, which writes it",
    )
  }
  if fresh == Some(text) {
    return found(
      Current,
      "`\{path}` is as this tide-cli's skeleton \{VERSION} writes it",
      "",
    )
  }
  match (unheaded(path, text), fresh) {
    (None, None) => None
    (None, Some(_)) =>
      found(
        Owned,
        "`\{path}` is the tool's own: its header line was deleted",
        "it stays the tool's own; to compare it with the skeleton's, \{compare()}",
      )
    (Some((head, body)), _) if hash(body) != head.hash => {
      let heading = match fresh.map(text => unheaded(path, text)) {
        Some(Some((_, body))) =>
          ", headed `\{header(path, body)}`, which you copy over it"
        _ => ""
      }
      found(
        Edited,
        "`\{path}` is headed as the skeleton's and was edited under its header",
        "\{owning}, which keeps your edits, or, once nothing of yours in it would be lost, take the skeleton's back: \{compare()}\{heading}",
      )
    }
    (Some((header, _)), Some(_)) => {
      let (unrecorded, record) = if tool.recorded {
        ("", "")
      } else {
        (
          " with no capability, and no \{record_path} records those the tool chose",
          "write \{record_path} holding the tool's `name`, its `skeleton` and the `capabilities` it chose, then ",
        )
      }
      found(
        Outdated(header.version),
        "`\{path}` is as skeleton \{header.version} wrote it, not as this tide-cli's skeleton \{VERSION} writes it\{unrecorded}",
        "\{record}run `tide-cli upgrade`, which writes it as this tide-cli does",
      )
    }
    (Some((header, _)), None) =>
      match capability_of(tool.name, path) {
        Some(capability) =>
          found(
            Unrecorded,
            "`\{path}` is headed as skeleton \{header.version}'s, a file of \{capability}, which \{record_path} does not record",
            compare(),
          )
        None =>
          found(
            Unwritten,
            "`\{path}` is headed as skeleton \{header.version}'s, and this tide-cli's skeleton \{VERSION} writes no such file",
            "delete it, or \{owning}",
          )
      }
  }
}
