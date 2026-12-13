///|
/// What `tide-cli moon` answers against the channel `c`, toolchains kept in
/// its root's moon, with no pair held from the run that started the test: its
/// exit code and stdout, stderr after it.
async fn tide_cli_moon(c : @scripts.Channel) -> (Int32, String) {
  let (code, out, err) = tide_cli(["moon"], env={
    "HOME": "\{c.bench.root}/home",
    "TIDE_CLI_MOONBIT_URL": "file://\{c.bench.root}/channel",
    "TIDE_CLI_MOON_ROOT": "\{c.bench.root}/moon",
    "TIDE_CLI_MOON_HOME": "",
    "TIDE_CLI_MOON": "",
    "TIDE_CLI_MOONC": "",
  })
  (code, out + err)
}

///|
async test "tide-cli moon resolves the toolchain as scripts/moon-path does, outside any repository, and answers it" {
  guard @scripts.Channel::new() is Some(c) else { return }
  defer @async.protect_from_cancel(() => c.remove())
  c.add("a")
  c.offer("a")
  let (code, said) = tide_cli_moon(c)
  assert_eq(code, 0, msg=said)
  let home = "\{c.bench.root}/moon/1.0.0-a+c0ffee"
  let want : Json = {
    "moon": Json::string(@scripts.pair("a").0),
    "moonc": Json::string(@scripts.pair("a").1),
    "home": Json::string(home),
  }
  assert_eq(@json.parse(said.split("\n").next().unwrap().to_owned()), want)
  // Installed where scripts/moon-path installs it, and reused.
  let installed = c.installed()
  assert_eq(installed.length(), 1, msg=installed.join("\n"))
  let (code, said) = tide_cli_moon(c)
  assert_eq(code, 0, msg=said)
  assert_true(!said.contains("installing"), msg=said)
  // No channel: refused with scripts/moon-path's reason, nothing changed.
  @fs.remove("\{c.bench.root}/channel/version.json")
  let (code, said) = tide_cli_moon(c)
  assert_eq(code, 1, msg=said)
  assert_true(
    said.has_prefix("{\"error\":") &&
    said.contains("moon-path: cannot read MoonBit's latest"),
    msg=said,
  )
  assert_eq(c.installed(), installed)
}
