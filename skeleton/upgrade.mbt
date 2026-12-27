///|
/// One file `upgrade` writes: its path in the tool, what it holds, and why.
#derive(Eq, Debug)
pub(all) struct Write {
  path : String
  text : String
  why : String
}

///|
/// One file `upgrade` leaves as it is, why, what to do with it, and
/// whether it needs integrating by hand: the skeleton's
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
/// those it leaves; and what the programs that call the tool must do now,
/// `None` when the skeletons between change nothing for them.
#derive(Eq, Debug)
pub(all) struct Plan {
  written : Array[Write]
  left : Array[Left]
  callers : String?
}

///|
/// The skeleton whose commands answer in words, and in JSON with `--json`
/// alone.
const WORDS : Int32 = 50

///|
/// What the programs that call the tool `name` must do once it is brought
/// here from the skeleton `from`.
fn callers(name : String, from : Int32) -> String? {
  guard from < WORDS else { return None }
  Some(
    "from skeleton \{WORDS} a command answers in words, and in JSON only with `--json`: each program that parses `\{name}`'s stdout must now pass it, including the tests the tool keeps of its own that read its binary's stdout. The tool takes `--json` from this upgrade on, also while its own `\{manual_path}` still answers JSON without it, so change the callers as soon as it is installed. JSON as before without the flag: a stream command's lines, `changes`, `db export`, and what `serve` sends over HTTP",
  )
}

///|
/// The line of the record `text` that is `<key> = <value>`, split where its
/// value starts and ends: what is before it, the key and `=` and the blanks
/// after it; the value, its quotes and brackets kept; and what is after it,
/// the blanks and the remark, `#` to the end of the line, if any. A `#` in a
/// quoted string is the string's.
fn entry(text : StringView, key : String) -> (String, String, String)? {
  for line in text.split("\n") {
    guard line.find("=") is Some(eq) && line[:eq].trim() == key else {
      continue
    }
    let rest = line[eq + 1:]
    let from = rest.trim_start(chars=" \t\r")
    // The value runs to the first `#` outside a quoted string, in UTF-16.
    let mut end = 0
    let mut quote : Char? = None
    let mut escaped = false
    for c in from {
      match quote {
        None if c == '#' => break
        None if c is ('"' | '\'') => quote = Some(c)
        Some('"') if escaped => escaped = false
        Some('"') if c == '\\' => escaped = true
        Some(q) if c == q => quote = None
        _ => ()
      }
      end += if c.to_int() > 0xFFFF { 2 } else { 1 }
    }
    let value = from[:end].trim_end(chars=" \t\r")
    return Some(
      (
        line[:eq + 1 + rest.length() - from.length()].to_owned(),
        value.to_owned(),
        from[value.length():].to_owned(),
      ),
    )
  }
  None
}

///|
/// A record's `value` without the quotes of a string.
fn unquoted(value : String) -> String {
  if value.length() >= 2 &&
    (
      (value.has_prefix("\"") && value.has_suffix("\"")) ||
      (value.has_prefix("'") && value.has_suffix("'"))
    ) {
    value[1:value.length() - 1].to_owned()
  } else {
    value
  }
}

///|
/// The value of `key` in the record `text`, a line `<key> = <value>`, a
/// string's without its quotes.
fn recorded(text : StringView, key : String) -> String? {
  entry(text, key).map(e => unquoted(e.1))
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
  listed(recorded(text, "capabilities").unwrap_or(""))
}

///|
/// The capabilities a record's list `value` holds, `["<capability>", …]`.
fn listed(value : String) -> Array[String] {
  value
  .trim(chars="[]")
  .split(",")
  .map(item => item.trim().trim(chars="\"'").to_owned())
  .filter(item => item != "")
  .collect()
}

///|
/// The record `text` at this skeleton, holding `chosen`: the values of its
/// `skeleton` and `capabilities` lines rewritten where they differ, each
/// line's remark kept, the latter added when it has none.
fn rerecorded(text : String, chosen : Array[String]) -> String {
  let list = chosen.map(c => "\"\{c}\"").join(", ")
  let mut has_list = chosen.is_empty()
  let lines = text
    .split("\n")
    .map(line => {
      if entry(line, "skeleton") is Some((before, value, after)) {
        if decimal(unquoted(value)) == Some(VERSION) {
          line.to_owned()
        } else {
          before + "\{VERSION}" + after
        }
      } else if entry(line, "capabilities") is Some((before, value, after)) {
        has_list = true
        if listed(value) == chosen {
          line.to_owned()
        } else {
          before + "[\{list}]" + after
        }
      } else {
        line.to_owned()
      }
    })
    .collect()
    .join("\n")
  if has_list {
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
    .map(m => "  \"\{pin(m)}\",\n")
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
/// The file of the binary, whose manual declares each command's fields.
let manual_path : String = "cmd/main/main.mbt"

///|
/// The core's `Request`, generated from the manual of `manual_path`.
let request_path : String = "core/request.mbt"

///|
/// What `tide-cli upgrade` does to the tool at `dir`, whose files are
/// `files` by their paths in it: each skeleton file missing, or headed with
/// its hash holding but not what this skeleton writes, written as this
/// skeleton writes it with the capabilities the tool chose; one whose
/// header the tool deleted, or that was edited under its header, left, and
/// a missing test of such a file with it (`tested`). Of the seeds it supplies
/// a missing `sendoff.toml` and the `setup` a MoonBit suite of `slimfit.toml` lacks
/// (`sourcing`); and the record's `skeleton` raised to this skeleton's,
/// last. Or every fault it refuses for.
pub fn upgrade(
  files : Map[String, String],
  dir~ : String,
) -> Result[Plan, Array[Fault]] {
  match tool(files, dir~) {
    Ok((name, from, chosen)) => {
      let upgrade = plan(files, name, from, chosen, adding=[])
      let path = "factorium.toml"
      if files.contains(path) {
        upgrade.left.push({
          path,
          why: "obsolete since the move to sendoff. The old [cut] commands are gone",
          fix: "this file may be deleted",
          integrate: false,
        })
      }
      Ok(upgrade)
    }
    Err(faults) => Err(faults)
  }
}

///|
/// What `upgrade` and `add` write to the tool `name`, at the skeleton `from`,
/// whose files are `files`, with the capabilities `chosen`, `adding` among them, those `add`
/// adds now: also their seeds where missing, and their modules in
/// `moon.mod`.
fn plan(
  files : Map[String, String],
  name : String,
  from : Int32,
  chosen : Array[String],
  adding~ : Array[String],
) -> Plan {
  let written = []
  let left : Array[Left] = []
  let naming = if chosen.is_empty() {
    ""
  } else {
    " with \{chosen.map(c => "`\{c}`").join(", ")}"
  }
  // The skeleton as the tool's record has it, before `adding`.
  let before = chosen.filter(c => !adding.contains(c))
  let was = filled(name, before)
  for file in filled(name, chosen) {
    let (path, fresh, kind) = file
    let why = match (kind, files.get(path)) {
      (Seed, None) if path == sendoff_path =>
        "missing: sendoff needs the Mac architecture and gate dependencies. The tool owns this file from here"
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
      (Skeleton, text) =>
        match
          status(
            { name, chosen, recorded: true, },
            chosen,
            path,
            text,
            fresh=Some(fresh),
          ) {
          Some({ state: Missing, .. }) =>
            // The table holds a file before its tests: `left` has it by now.
            match tested(path) {
              Some(source) if left.iter().any(l => l.path == source) => {
                left.push(untested(name, path, source, chosen~))
                continue
              }
              _ => "missing: this skeleton writes it\{naming}"
            }
          Some({ state: Outdated(version), .. }) =>
            "as skeleton \{version} wrote it, its hash holding: written as this tide-cli's skeleton \{VERSION} writes it\{naming}"
          Some({ state: Edited | Owned, .. } as status) => {
            let old = was.iter().find_first(f => f.0 == path).map(f => f.1)
            let text = text.unwrap_or("")
            left.push(
              kept(name, status, text, recorded=before, chosen~, old~, fresh~),
            )
            continue
          }
          _ => continue
        }
    }
    written.push({ path, text: fresh, why, })
  }
  // core/request.mbt is generated from cmd/main/main.mbt's manual: beside
  // a manual the tool keeps, the skeleton's would be another tool's. Unless
  // the tool's is the skeleton's as it stood: then its manual declares no
  // command of its own, and the skeleton's is what it writes once
  // integrated, which the core written beside it needs to compile, and the
  // test that writes it from the manual with it. Else, the tool's lacking
  // the skeleton's change, the core names commands it does not declare:
  // the change is carried in by hand, which needs no compile, before it is
  // written from the manual again.
  if left.iter().any(l => l.path == manual_path) {
    let upper = name.to_upper().replace_all(old="-", new="_")
    let regenerate = "once `\{manual_path}` holds what it should, run `\{upper}_REQUEST=write moon test --target native -p \{name}/cmd/main`, which writes it from the tool's manual"
    let carried = integration(
      name,
      request_path,
      recorded=before,
      chosen~,
      then="\{regenerate}, then \{integration_checks}",
    )
    let why = "generated from the manual of `\{manual_path}`, which is left"
    match
      (
        left.search_by(l => l.path == request_path),
        written.search_by(w => w.path == request_path),
      ) {
      (Some(j), _) if left[j].integrate =>
        left[j] = { ..left[j], why: "\{why}; \{left[j].why}", fix: carried, }
      (_, Some(i)) => {
        let own = files.get(request_path)
        let old = was.iter().find_first(f => f.0 == request_path).map(f => f.1)
        let (had, wants) = (
          body(request_path, old.unwrap_or("")),
          body(request_path, written[i].text),
        )
        left.push(
          if own == old {
            {
              path: request_path,
              why: "\{why}: written as the skeleton's manual generates it, which the tool's was",
              fix: regenerate,
              integrate: false,
            }
          } else {
            written.remove(i) |> ignore
            match own {
              Some(text) if had != wants &&
                !adapted(body(request_path, text), was=had, will=wants) =>
                {
                  path: request_path,
                  why: "\{why}: the skeleton's would be another tool's; it does not hold the skeleton's change with \{chosen_list(adding)}, which the core written beside it names: it needs integrating by hand",
                  fix: carried,
                  integrate: true,
                }
              _ =>
                {
                  path: request_path,
                  why: "\{why}: the skeleton's would be another tool's",
                  fix: regenerate,
                  integrate: false,
                }
            }
          },
        )
      }
      _ => ()
    }
  }
  let importers = capabilities.filter(c => {
    adding.contains(c.name) && !c.modules.is_empty()
  })
  let moon_mod = files.get("moon.mod").unwrap_or("")
  let text = importing(moon_mod, importers.map(c => c.modules).flatten())
  if text != moon_mod {
    written.push({
      path: "moon.mod",
      text,
      why: importers
      .map(c => "`\{c.name}` imports \{quoted(c.modules).join(" and ")}")
      .join("; ") +
      ", pinned as tide-cli pins them",
    })
  }
  if files.get(slimfit_path) is Some(slimfit) {
    let text = sourcing(slimfit)
    if text != slimfit {
      written.push({
        path: slimfit_path,
        text,
        why: "its MoonBit suite has no `setup`: it sources `scripts/moon-path` first, as this tide-cli's skeleton \{VERSION} writes it, so slimfit builds on the gate's toolchain wherever it is started",
      })
    }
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
  { written, left, callers: callers(name, from), }
}

///|
/// The tool's slimfit configuration, a seed `upgrade` adds the setup to.
let slimfit_path : String = "slimfit.toml"

///|
/// `slimfit` with the setup the skeleton's own gives a MoonBit suite, the
/// remark above it as the seed has it, after the last line of each
/// `[[suite]]` whose `preset` is `moonbit` and that sets no `setup`: so each
/// of its commands sources `scripts/moon-path` first, wherever slimfit is
/// started. Keep the tool's own check settings.
fn sourcing(slimfit : String) -> String {
  let seed = t_slimfit_toml.split("\n").collect()
  guard seed.search_by(line => entry(line, "setup") is Some(_)) is Some(at) else {
    return slimfit
  }
  let mut from = at
  while from > 0 && seed[from - 1].has_prefix("#") {
    from -= 1
  }
  let setup = seed[from:at + 1].join("\n")
  // Each table, split at its header; the one before the first header, the
  // text before it, starts with the newline put first.
  ("\n" + slimfit)
  .split("\n[")
  .map(table => {
    let body = table.trim_end(chars="\n")
    if table.has_prefix("[suite]]") &&
      recorded(table, "preset") == Some("moonbit") &&
      recorded(table, "setup") is None {
      body.to_owned() + "\n" + setup + table[body.length():].to_owned()
    } else {
      table.to_owned()
    }
  })
  .collect()
  .join("\n[")[1:].to_owned()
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
  let known = capabilities.iter().find_first(c => c.name == capability)
  if known is None {
    faults.push(Fault::new(UnknownCapability, name="", dir~, capability~))
  }
  match (tool, known) {
    (Some((name, from, chosen)), Some({ brings: needs, requires, .. })) if faults.is_empty() => {
      let lacks = requires.filter(c => !chosen.contains(c))
      let adding = [..needs, capability].filter(c => !chosen.contains(c))
      let has = chosen.filter(c => stores.contains(c))
      // The other store, which `add` would bring or the capability requires:
      // refused before what the tool lacks, which it could never add.
      let other = [..lacks, ..adding]
        .iter()
        .find_first(c => stores.contains(c) && !has.is_empty())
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
              lacks=[..requires, capability],
            ),
          ])
        None if !lacks.is_empty() =>
          Err([Fault::new(NeedsCapability, name~, dir~, capability~, lacks~)])
        None => {
          let plan = plan(files, name, from, [..chosen, ..adding], adding~)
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
