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
/// skeleton writes it otherwise: why, and how to take the skeleton's.
#derive(Eq, Debug)
pub(all) struct Left {
  path : String
  why : String
  fix : String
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
/// The capabilities `add` adds: none until the layer of each (ADR 0001).
let capabilities : Array[String] = []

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
/// The tool's name and the skeleton its record names, or every fault.
fn tool(
  files : Map[String, String],
  dir~ : String,
) -> Result[(String, Int32), Array[Fault]] {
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
    Some(n) if faults.is_empty() => Ok((name, n))
    _ => Err(faults)
  }
}

///|
/// What `tide-cli upgrade` does to the tool at `dir`, whose files are
/// `files` by their paths in it: each skeleton file missing, or headed with
/// its hash holding but not what this skeleton writes, written as this
/// skeleton writes it; one whose header the tool deleted, or that was
/// edited under its header, left; no seed written; and the record's
/// `skeleton` raised to this skeleton's, last. Or every fault it refuses
/// for.
pub fn upgrade(
  files : Map[String, String],
  dir~ : String,
) -> Result[Plan, Array[Fault]] {
  let (name, skeleton) = match tool(files, dir~) {
    Ok(tool) => tool
    Err(faults) => return Err(faults)
  }
  let written = []
  let left = []
  for file in filled(name) {
    let (path, fresh, kind) = file
    guard kind is Skeleton else { continue }
    let why = match files.get(path) {
      None => "missing: this skeleton writes it"
      Some(text) if text == fresh => continue
      Some(text) =>
        match unheaded(path, text) {
          None => {
            left.push({
              path,
              why: "its header line was deleted: it is the tool's own, never written",
              fix: "to take the skeleton's back, delete it and run `tide-cli upgrade`",
            })
            continue
          }
          Some((header, body)) if hash(body) != header.hash => {
            left.push({
              path,
              why: "edited under its header: the hash it records no longer holds",
              fix: "make it the tool's own by deleting its header line, or delete it and run `tide-cli upgrade` to take the skeleton's",
            })
            continue
          }
          Some((header, _)) =>
            "as skeleton \{header.version} wrote it, its hash holding: written as this tide-cli's skeleton \{VERSION} writes it"
        }
    }
    written.push({ path, text: fresh, why, })
  }
  if skeleton < VERSION {
    let record = files[record_path]
      .split("\n")
      .map(line => {
        if recorded(line, "skeleton") is Some(_) {
          "skeleton = \{VERSION}"
        } else {
          line.to_owned()
        }
      })
      .collect()
      .join("\n")
    written.push({
      path: record_path,
      text: record,
      why: "records skeleton \{skeleton}; this tide-cli's is \{VERSION}",
    })
  }
  Ok({ written, left, })
}

///|
/// What `tide-cli add <capability>` does: what `upgrade` does, with the
/// capability added; or every fault, `unknown_capability` among them.
pub fn add(
  files : Map[String, String],
  capability : String,
  dir~ : String,
) -> Result[Plan, Array[Fault]] {
  let faults = match tool(files, dir~) {
    Ok(_) => []
    Err(faults) => faults
  }
  if !capabilities.contains(capability) {
    faults.push(Fault::new(UnknownCapability, name="", dir~, capability~))
  }
  if faults.is_empty() {
    upgrade(files, dir~)
  } else {
    Err(faults)
  }
}
