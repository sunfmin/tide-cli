///|
/// `chosen` in the order `add` takes them: each after those it requires,
/// as the table of capabilities lists them.
fn in_order(chosen : Array[String]) -> Array[String] {
  capabilities.filter(c => chosen.contains(c.0)).map(c => c.0)
}

///|
/// The commands that write the tool `name` with the capabilities `chosen`
/// as this tide-cli's skeleton writes it, into `scratch`, a directory
/// outside the tool's repository: `new`, then `add` each in order.
fn rebuilt(
  name : String,
  chosen : Array[String],
  scratch~ : String = "<scratch>",
) -> String {
  let steps = ["`tide-cli new \{name} --dir \{scratch}`"]
  for c in in_order(chosen) {
    steps.push("`tide-cli add \{c} --dir \{scratch}`")
  }
  steps.join(", then ")
}

///|
/// How to see the file at `path` of the tool `name` as this tide-cli's
/// skeleton writes it, outside the tool: the commands that write it with
/// the capabilities the tool's record holds, `recorded`, `None` where it
/// has no record. Where none of them writes it, says why and names no
/// command: the capability whose file it is goes unrecorded, or no
/// template of this skeleton writes it.
pub fn where_written(
  name : String,
  path : String,
  recorded~ : Array[String]?,
) -> String {
  let chosen = recorded.unwrap_or([])
  if filled(name, chosen).iter().any(f => f.0 == path) {
    let none = if recorded is None {
      " as it is with no capability, since no \{record_path} records those the tool chose"
    } else {
      ""
    }
    return "running \{rebuilt(name, chosen)} writes it at `<scratch>/\{path}`\{none}"
  }
  match capability_of(name, path) {
    Some(capability) => {
      let record = if recorded is None {
        "no \{record_path} records the capabilities the tool chose"
      } else {
        "\{record_path}'s `capabilities` holds no \{capability}"
      }
      "\{record}, and `\{path}` is a file of \{capability}, so no command writes it as the tool's skeleton would: record in `capabilities` each capability the tool chose, then ask again"
    }
    None =>
      "this tide-cli's skeleton writes no `\{path}`, so no command writes it again"
  }
}

///|
/// The capability whose file of the tool `name` is at `path`, as a
/// sentence names it, where a template writes it only with one: `db` or
/// `postgres` for a store's.
pub fn capability_of(name : String, path : String) -> String? {
  let template = files_table
    .iter()
    .find_first(f => f.0.replace_all(old="{{name}}", new=name) == path)
  match template {
    Some((_, _, _, "")) | None => None
    Some((_, _, _, "store")) => Some("`db` or `postgres`")
    Some((_, _, _, mark)) => Some("`\{mark}`")
  }
}

///|
/// The text under a skeleton file's header, or the file whole when it has
/// none.
fn body(path : String, text : String) -> String {
  match unheaded(path, text) {
    Some((_, body)) => body
    None => text
  }
}

///|
/// The lines of `text` that say something, trimmed, as a set.
fn said(text : String) -> Set[String] {
  let lines : Set[String] = Set([])
  for line in text.split("\n") {
    let line = line.trim()
    if line != "" {
      lines.insert(line.to_owned())
    }
  }
  lines
}

///|
/// Whether `text`, a file the tool keeps, already holds what the skeleton's
/// changes from `was` to `will`: every line `will` adds, and none it takes
/// away.
fn adapted(text : String, was~ : String, will~ : String) -> Bool {
  let (have, had, want) = (said(text), said(was), said(will))
  want.iter().all(line => had.contains(line) || have.contains(line)) &&
  had.iter().all(line => want.contains(line) || !have.contains(line))
}

///|
/// The file at `path` that `upgrade` and `add` leave: `text` under any
/// header, which the tool `name` keeps; its header deleted, or `edited`
/// under it. It needs integrating when the skeleton's, `fresh`, changes
/// between the capabilities `recorded` and those `chosen` and `text` does
/// not hold that change.
fn kept(
  name : String,
  path : String,
  text : String,
  recorded~ : Array[String],
  chosen~ : Array[String],
  fresh~ : String,
  edited~ : Bool,
) -> Left {
  let was = filled(name, recorded)
    .iter()
    .find_first(f => f.0 == path)
    .map(f => body(path, f.1))
    .unwrap_or("")
  let will = body(path, fresh)
  let integrate = was != will && !adapted(text, was~, will~)
  let why = if edited {
    "edited under its header: the hash it records no longer holds"
  } else {
    "its header line was deleted: it is the tool's own, never written"
  }
  let changing = chosen.filter(c => !recorded.contains(c))
  if integrate {
    return {
      path,
      why: "\{why}; the skeleton's changes with \{chosen_list(changing)}, and it does not hold that change: it needs integrating by hand",
      fix: integration(name, path, recorded~, chosen~),
      integrate,
    }
  }
  let compare = where_written(name, path, recorded=Some(chosen))
  let fix = if edited {
    "make it the tool's own by deleting its header line, or, once nothing of yours in it would be lost, take the skeleton's back: \{compare}, which you copy over it"
  } else {
    "it stays the tool's own; to compare it with the skeleton's, \{compare}"
  }
  { path, why, fix, integrate, }
}

///|
/// How to integrate by hand, never deleting the tool's own, what the
/// skeleton's `path` changes between the capabilities `recorded` and
/// `chosen`: the commands that write both outside the tool, the diff
/// between them, and the checks after.
fn integration(
  name : String,
  path : String,
  recorded~ : Array[String],
  chosen~ : Array[String],
) -> String {
  "keep it and carry the skeleton's change into it by hand: outside the repository, run \{rebuilt(name, recorded, scratch="<before>")}; and \{rebuilt(name, chosen, scratch="<after>")}; `diff <before>/\{path} <after>/\{path}` shows the change; make it in `\{path}`, then run `moon check --deny-warn --target native` and `./gate.sh`"
}
