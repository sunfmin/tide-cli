///|
/// One file `upgrade` writes: its path in the tool, what it holds, and why.
#derive(Eq, Debug)
pub(all) struct Write {
  path : String
  text : String
  why : String
}

///|
/// One file of the skeleton's that `upgrade` leaves as it is, though this
/// skeleton writes it otherwise: why, how to compare it with the
/// skeleton's, and whether it needs integrating by hand: the skeleton's
/// changes with the capabilities `add` adds, and the file lacks what they
/// add or holds what they take away.
#derive(Eq, Debug)
pub(all) struct Left {
  path : String
  why : String
  fix : String
  integrate : Bool
}

///|
/// What `upgrade` does to a tool: the files it writes, the record last, and
/// those it leaves.
#derive(Eq, Debug)
pub(all) struct Plan {
  written : Array[Write]
  left : Array[Left]
}

///|
/// The capabilities `add` adds, each with the modules it imports into the
/// tool's `moon.mod`, at the versions tide-cli's own `moon.mod` pins; the
/// capabilities it brings, which `add` adds with it: `jobs` keeps its jobs
/// in the store, and `job follow` is a stream; and those it requires, which
/// `add` refuses it without: `session` and `operators` keep their rows in
/// `db`'s store and authenticate `serve`'s requests, and `support`'s users
/// are `session`'s, who answers them `operators`'. `postgres` imports
/// `moonbitlang/async` for its driver's sake: at the version pinned here,
/// the driver runs on `moonbitlang/core/async`, as the tool does.
let capabilities : Array[(String, Array[String], Array[String], Array[String])] = [
  ("db", ["moonbitstack/moonsqlite", "moonbitstack/moondb"], [], []),
  ("postgres", ["moonbit-community/postgres", "moonbitlang/async"], [], []),
  ("serve", [], [], []),
  ("stream", [], [], []),
  ("jobs", [], ["db", "stream"], []),
  ("session", ["moonbitlang/x"], [], ["db", "serve"]),
  ("operators", ["moonbitlang/x"], [], ["db", "serve"]),
  ("support", ["moonbitlang/x"], [], ["db", "serve", "session", "operators"]),
]

///|
/// The value of `key` in the record `text`, a line `<key> = <value>`.
fn recorded(text : StringView, key : String) -> String? {
  for line in text.split("\n") {
    guard line.find("=") is Some(eq) else { continue }
    if line[:eq].trim() == key {
      return Some(line[eq + 1:].trim().trim(chars="\"").to_owned())
    }
  }
  None
}

///|
/// The capabilities the tool whose files are `files` chose, as its record
/// holds them: its line `capabilities = ["<capability>", …]`, none without
/// one.
pub fn chosen(files : Map[String, String]) -> Array[String] {
  chosen_in(files.get(record_path).unwrap_or(""))
}

///|
/// The capabilities the record `text` holds.
fn chosen_in(text : String) -> Array[String] {
  recorded(text, "capabilities")
  .unwrap_or("")
  .trim(chars="[]")
  .split(",")
  .map(item => item.trim().trim(chars="\"").to_owned())
  .filter(item => item != "")
  .collect()
}

///|
/// The record `text` at this skeleton, holding `chosen`: its `skeleton`
/// and `capabilities` lines rewritten, the latter added when it has none.
fn rerecorded(text : String, chosen : Array[String]) -> String {
  let list = chosen.map(c => "\"\{c}\"").join(", ")
  let mut listed = chosen.is_empty()
  let lines = text
    .split("\n")
    .map(line => {
      if recorded(line, "skeleton") is Some(_) {
        "skeleton = \{VERSION}"
      } else if recorded(line, "capabilities") is Some(_) {
        listed = true
        "capabilities = [\{list}]"
      } else {
        line.to_owned()
      }
    })
    .collect()
    .join("\n")
  if listed {
    lines
  } else {
    lines.trim_end(chars="\n").to_owned() + "\ncapabilities = [\{list}]\n"
  }
}

///|
/// `moon_mod` importing each of `modules` it does not import yet, at the
/// version tide-cli's own `moon.mod` pins: into its `import` block, or a
/// block of its own when it has none.
fn importing(moon_mod : String, modules : Array[String]) -> String {
  let lines = modules
    .filter(m => !moon_mod.contains("\"\{m}@"))
    .map(m => {
      // A line of the import block: its comment names modules too.
      let from = v_moon_mod.find("\n  \"\{m}@").map(i => i + 3).unwrap_or(0)
      let pin = v_moon_mod[from:].split(",").next().unwrap_or("")
      "  \{pin},\n"
    })
    .join("")
  if lines == "" {
    moon_mod
  } else {
    match moon_mod.find("import {\n") {
      Some(i) =>
        moon_mod[:i + 9].to_owned() + lines + moon_mod[i + 9:].to_owned()
      None =>
        moon_mod.trim_end(chars="\n").to_owned() +
        "\n\nimport {\n" +
        lines +
        "}\n"
    }
  }
}

///|
/// The tool's name, the skeleton its record names and the capabilities it
/// chose, or every fault.
fn tool(
  files : Map[String, String],
  dir~ : String,
) -> Result[(String, Int32, Array[String]), Array[Fault]] {
  let record = files.get(record_path).unwrap_or("")
  let name = recorded(record, "name").unwrap_or("")
  let skeleton = recorded(record, "skeleton").bind(decimal)
  let faults = []
  match skeleton {
    None => faults.push(Fault::new(NoSkeleton, name~, dir~))
    Some(n) if n > VERSION =>
      faults.push(Fault::new(NewerSkeleton, name~, dir~, recorded=n))
    Some(_) => ()
  }
  if skeleton is Some(_) && !good_name(name) {
    faults.push(Fault::new(BadName, name~, dir~))
  }
  match skeleton {
    Some(n) if faults.is_empty() => Ok((name, n, chosen(files)))
    _ => Err(faults)
  }
}

///|
/// What `tide-cli upgrade` does to the tool at `dir`, whose files are
/// `files` by their paths in it: each skeleton file missing, or headed with
/// its hash holding but not what this skeleton writes, written as this
/// skeleton writes it with the capabilities the tool chose; one whose
/// header the tool deleted, or that was edited under its header, left; no
/// seed written; and the record's `skeleton` raised to this skeleton's,
/// last. Or every fault it refuses for.
pub fn upgrade(
  files : Map[String, String],
  dir~ : String,
) -> Result[Plan, Array[Fault]] {
  match tool(files, dir~) {
    Ok((name, _, chosen)) => Ok(plan(files, name, chosen, adding=[]))
    Err(faults) => Err(faults)
  }
}

///|
/// What `upgrade` and `add` write to the tool `name` whose files are
/// `files`, with the capabilities `chosen`, `adding` among them, those `add`
/// adds now: also their seeds where missing, and their modules in
/// `moon.mod`.
fn plan(
  files : Map[String, String],
  name : String,
  chosen : Array[String],
  adding~ : Array[String],
) -> Plan {
  let written = []
  let left = []
  let naming = if chosen.is_empty() {
    ""
  } else {
    " with \{chosen.map(c => "`\{c}`").join(", ")}"
  }
  let before = chosen_in(files.get(record_path).unwrap_or(""))
  for file in filled(name, chosen) {
    let (path, fresh, kind) = file
    let why = match (kind, files.get(path)) {
      (Seed, None) if files_table
        .iter()
        .find_first(f => f.0 == path && marks(adding).contains(f.3))
        is Some((_, _, _, mark)) => {
        let capability = adding
          .iter()
          .find_first(c => c == mark || (mark == "store" && stores.contains(c)))
          .unwrap_or(mark)
        "missing: the tool's own from here, which `\{capability}` starts"
      }
      (Seed | Record, _) => continue
      (Skeleton, None) => "missing: this skeleton writes it\{naming}"
      (Skeleton, Some(text)) if text == fresh => continue
      (Skeleton, Some(text)) =>
        match unheaded(path, text) {
          None => {
            left.push(
              kept(
                name,
                path,
                text,
                recorded=before,
                chosen~,
                fresh~,
                edited=false,
              ),
            )
            continue
          }
          Some((header, body)) if hash(body) != header.hash => {
            left.push(
              kept(
                name,
                path,
                body,
                recorded=before,
                chosen~,
                fresh~,
                edited=true,
              ),
            )
            continue
          }
          Some((header, _)) =>
            "as skeleton \{header.version} wrote it, its hash holding: written as this tide-cli's skeleton \{VERSION} writes it\{naming}"
        }
    }
    written.push({ path, text: fresh, why, })
  }
  let importers = capabilities.filter(c => {
    adding.contains(c.0) && !c.1.is_empty()
  })
  let moon_mod = files.get("moon.mod").unwrap_or("")
  let text = importing(moon_mod, importers.map(c => c.1).flatten())
  if text != moon_mod {
    written.push({
      path: "moon.mod",
      text,
      why: importers
      .map(c => "`\{c.0}` imports \{c.1.map(m => "`\{m}`").join(" and ")}")
      .join("; ") +
      ", pinned as tide-cli pins them",
    })
  }
  let record = files[record_path]
  let text = rerecorded(record, chosen)
  if text != record {
    written.push({
      path: record_path,
      text,
      why: "records skeleton \{recorded(record, "skeleton").unwrap_or("")} and \{chosen_list(chosen_in(record))}; this tide-cli's is \{VERSION}, \{chosen_list(chosen)}",
    })
  }
  { written, left, }
}

///|
/// `chosen`, as a record's `why` names them.
fn chosen_list(chosen : Array[String]) -> String {
  if chosen.is_empty() {
    "no capability"
  } else {
    chosen.map(c => "`\{c}`").join(", ")
  }
}

///|

///|
/// What `tide-cli add <capability>` does: what `upgrade` does, with the
/// capability added, and each it needs that the tool has not chosen before
/// it, their seeds written where missing and their modules imported; or
/// every fault, `unknown_capability` among them, and `one_store` when it
/// would give a tool with one store the other, and `needs_capability` when
/// the tool lacks one it requires. Adding one the tool has is an upgrade.
/// With `strict`, it refuses `needs_integration` for each file it would
/// leave that needs integrating by hand, so it writes nothing, the record
/// neither.
pub fn add(
  files : Map[String, String],
  capability : String,
  dir~ : String,
  strict~ : Bool = false,
) -> Result[Plan, Array[Fault]] {
  let (tool, faults) = match tool(files, dir~) {
    Ok(tool) => (Some(tool), [])
    Err(faults) => (None, faults)
  }
  let known = capabilities.iter().find_first(c => c.0 == capability)
  if known is None {
    faults.push(Fault::new(UnknownCapability, name="", dir~, capability~))
  }
  match (tool, known) {
    (Some((name, _, chosen)), Some((_, _, needs, requires))) if faults.is_empty() => {
      let lacks = requires.filter(c => !chosen.contains(c))
      let adding = [..needs, capability].filter(c => !chosen.contains(c))
      let has = chosen.filter(c => stores.contains(c))
      // The other store, which `add` would bring or the capability requires:
      // refused before what the tool lacks, which it could never add.
      let other = [..lacks, ..adding]
        .iter()
        .find_first(c => stores.contains(c) && !has.is_empty())
      if other is None && !lacks.is_empty() {
        return Err([
          Fault::new(NeedsCapability, name~, dir~, capability~, lacks~),
        ])
      }
      match other {
        Some(other) =>
          Err([
            Fault::new(
              OneStore,
              name~,
              dir~,
              capability~,
              store=has[0],
              other~,
              lacks=in_order([..requires, capability]),
            ),
          ])
        None => {
          let plan = plan(files, name, [..chosen, ..adding], adding~)
          let unintegrated = plan.left.filter(l => l.integrate)
          if strict && !unintegrated.is_empty() {
            return Err(
              unintegrated.map(l => {
                Fault::new(NeedsIntegration, name~, dir~, capability~, left=l)
              }),
            )
          }
          Ok(plan)
        }
      }
    }
    _ => Err(faults)
  }
}
