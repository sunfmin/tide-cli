///|
test "a capability's requires changed in the catalogue changes the needs_capability text, no prose edited" {
  let changed = capabilities.map(c => {
    if c.requires.length() == 4 {
      { ..c, requires: ["db"], }
    } else {
      c
    }
  })
  let was = requirements(capabilities)
  let now = requirements(changed)
  let last = capabilities[capabilities.length() - 1].name
  assert_true(
    was.contains("`\{last}` needs `db`, `serve`, `session` and `operators`"),
  )
  assert_true(now.contains("`\{last}` needs `db`"))
  assert_true(!now.contains("`\{last}` needs `db`, `serve`"))
  // What the manual's `{const:REQUIRES}` stands for, in `tide-cli add --help`
  // and the refusal `needs_capability`'s help, is this text.
  assert_eq(
    catalogue_constants().iter().find_first(c => c.0 == "REQUIRES"),
    Some(("REQUIRES", was)),
  )
  assert_true(@help.Table::help(NeedsCapability).contains("{const:REQUIRES}"))
}

///|
/// The paths `moon.pkg` embeds from tide-cli's own tree, `../<path>`.
fn embedded(moon_pkg : String) -> Array[String] {
  moon_pkg
  .split("\n")
  .filter_map(line => {
    let line = line.trim()
    guard line.has_prefix("\"input\": \"../") else { return None }
    Some(line["\"input\": \"../".length():].trim_end(chars="\",").to_owned())
  })
  .collect()
}

///|
async test "moon.pkg embeds each capability's runtime files as the catalogue lists them, and no other" {
  // The trees every tool is given, copied as they are: the rest of what
  // moon.pkg embeds from tide-cli's own tree is a capability's runtime.
  let core = files_table
    .filter(f => f.3 == "")
    .map(f => f.0.split("/").next().unwrap_or("").to_owned())
  let runtime = embedded(@fs.read_text("skeleton/moon.pkg")).filter(path => {
    path != "moon.mod" &&
    !core.contains(path.split("/").next().unwrap_or("").to_owned())
  })
  let catalogued = capabilities.map(c => c.files.map(f => f.0)).flatten()
  runtime.sort()
  catalogued.sort()
  assert_eq(runtime, catalogued)
}

///|
test "embedded reads the paths moon.pkg embeds from tide-cli's own tree" {
  let moon_pkg =
    #|      "input": "templates/gate.sh.tmpl",
    #|      "input": "../db/db.mbt",
    #|      "input": "../moon.mod",
  assert_eq(embedded(moon_pkg), ["db/db.mbt", "moon.mod"])
}
