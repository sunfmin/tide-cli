///|
/// What `tide-cli` prints when run: its name and version.
fn version_line() -> String {
  "tide-cli 0.1.0"
}

///|
/// Entry point of the tide-cli binary.
fn main {
  println(version_line())
}
