///|
/// MoonBit's default channel's toolchain, found or installed as
/// `scripts/moon-path` does, by running this tide-cli's own copy of it, so
/// no repository is needed: `{"moon", "moonc", "home"}`, what `moon version`
/// and `moonc -v` print and its `MOON_HOME`. `Err` holds what moon-path said
/// when it failed, having changed nothing it did not make.
pub async fn moon() -> Result[Json, String] {
  // Sourced as the body of a function, so its `return 1` returns from it
  // as from a sourced file; then the pair it exported, a line each.
  let script = "_tide_cli_moon() {\n\{@skeleton.moon_path()}\n}\n_tide_cli_moon || exit 1\nprintf '%s\\n%s\\n%s\\n' \"$TIDE_CLI_MOON\" \"$TIDE_CLI_MOONC\" \"$TIDE_CLI_MOON_HOME\"\n"
  let ran = @process.run("sh", ["-c", script], stdout=Collect, stderr=Collect, accepted_exit_code=_ => {
    true
  }) catch {
    error => return Err("`sh` could not be run: \{error}")
  }
  let said = ran.stderr_text().trim().to_owned()
  let lines = ran
    .stdout_text()
    .split("\n")
    .map(line => line.to_owned())
    .collect()
  match (ran.exit_code, lines) {
    (0, [moon, moonc, home, ..]) =>
      Ok({
        "moon": Json::string(moon),
        "moonc": Json::string(moonc),
        "home": Json::string(home),
      })
    (0, _) => Err("moon-path named no toolchain: \{ran.stdout_text()}")
    (_, _) if said != "" => Err(said)
    (code, _) => Err("moon-path exited \{code}, saying nothing")
  }
}
