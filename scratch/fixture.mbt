///|
/// Writes a test fixture. Only the child opens an executable for writing.
/// Otherwise a concurrent test can fork with that descriptor open and
/// Linux refuses to run the file (ETXTBSY) until the child closes it.
pub async fn write_fixture(
  path : String,
  text : String,
  executable~ : Bool,
) -> Unit {
  if executable {
    let script =
      #|printf '%s' "$2" >"$1" && exec chmod 755 "$1"
    let ran = @process.run("sh", ["-c", script, "sh", path, text])
    assert_eq(ran.exit_code, 0, msg=path)
  } else {
    @fs.write_text(path, text, create_mode=CreateOrTruncate, permission=0o644)
  }
}
