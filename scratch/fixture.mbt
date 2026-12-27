///|
/// Writes a test fixture. Only the child opens an executable for writing.
/// Otherwise a concurrent test can fork with that descriptor open and
/// Linux refuses to run the file (ETXTBSY) until the child closes it.
/// The child copies a plain file: Windows changes text given as an argument.
pub async fn write_fixture(
  path : String,
  text : String,
  executable~ : Bool,
) -> Unit {
  let plain = if executable { "\{path}.plain" } else { path }
  @fs.write_text(plain, text, create_mode=CreateOrTruncate, permission=0o644)
  if executable {
    let script =
      #|cp "$1.plain" "$1" && rm "$1.plain" && exec chmod 755 "$1"
    let ran = @process.run("sh", ["-c", script, "sh", path])
    assert_eq(ran.exit_code, 0, msg=path)
  }
}
