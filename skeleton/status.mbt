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
  /// writes: an older skeleton wrote it.
  Outdated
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
  let all = sorting(files, tool, tool.chosen)
  all.sort_by_key(s => s.path)
  all
}

///|
/// How to make a file headed as the skeleton's the tool's own.
let owning : String = "make it the tool's own by deleting its header line"

///|
/// The status of each file of the skeleton's of `tool`, whose files are
/// `files`, with the capabilities `chosen`: each skeleton file it writes,
/// in the order it writes them, then each other file headed as the
/// skeleton's, by path.
fn sorting(
  files : Map[String, String],
  tool : Tool,
  chosen : Array[String],
) -> Array[Status] {
  let name = tool.name
  let compare = (path : String) => {
    where_written(
      name,
      path,
      recorded=if tool.recorded { Some(chosen) } else { None },
    )
  }
  let expected = filled(name, chosen)
  let found = []
  let edited = (path : String, fresh : String?) => {
    let heading = match fresh.map(text => unheaded(path, text)) {
      Some(Some((_, body))) =>
        ", headed `\{header(path, body)}`, which you copy over it"
      _ => ""
    }
    {
      path,
      state: Edited,
      finding: "`\{path}` is headed as the skeleton's and was edited under its header",
      fix: "\{owning}, which keeps your edits, or, once nothing of yours in it would be lost, take the skeleton's back: \{compare(path)}\{heading}",
    }
  }
  for file in expected {
    guard file is (path, fresh, Skeleton) else { continue }
    let status = match files.get(path) {
      None =>
        {
          path,
          state: Missing,
          finding: "`\{path}` is missing: this skeleton writes it",
          fix: "run `tide-cli upgrade`, which writes it",
        }
      Some(text) if text == fresh =>
        {
          path,
          state: Current,
          finding: "`\{path}` is as this tide-cli's skeleton \{VERSION} writes it",
          fix: "",
        }
      Some(text) =>
        match unheaded(path, text) {
          Some((header, body)) if hash(body) == header.hash => {
            let (unrecorded, record) = if tool.recorded {
              ("", "")
            } else {
              (
                " with no capability, and no \{record_path} records those the tool chose",
                "write \{record_path} holding the tool's `name`, its `skeleton` and the `capabilities` it chose, then ",
              )
            }
            {
              path,
              state: Outdated,
              finding: "`\{path}` is as skeleton \{header.version} wrote it, not as this tide-cli's skeleton \{VERSION} writes it\{unrecorded}",
              fix: "\{record}run `tide-cli upgrade`, which writes it as this tide-cli does",
            }
          }
          Some(_) => edited(path, Some(fresh))
          None =>
            {
              path,
              state: Owned,
              finding: "`\{path}` is the tool's own: its header line was deleted",
              fix: "it stays the tool's own; to compare it with the skeleton's, \{compare(path)}",
            }
        }
    }
    found.push(status)
  }
  let others = files
    .keys()
    .filter(path => !expected.iter().any(f => f.0 == path))
    .collect()
  others.sort()
  for path in others {
    guard unheaded(path, files[path]) is Some((header, body)) else { continue }
    if hash(body) != header.hash {
      found.push(edited(path, None))
      continue
    }
    match capability_of(name, path) {
      Some(capability) =>
        found.push({
          path,
          state: Unrecorded,
          finding: "`\{path}` is headed as skeleton \{header.version}'s, a file of \{capability}, which \{record_path} does not record",
          fix: compare(path),
        })
      None =>
        found.push({
          path,
          state: Unwritten,
          finding: "`\{path}` is headed as skeleton \{header.version}'s, and this tide-cli's skeleton \{VERSION} writes no such file",
          fix: "delete it, or \{owning}",
        })
    }
  }
  found
}
