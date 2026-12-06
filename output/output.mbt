///|
/// Prints `answer`, the command's one JSON object, on a line of stdout. A
/// reader that closed early ends the tool quietly: the native runtime leaves
/// SIGPIPE at its default, so the write ends the process with nothing on
/// stderr.
pub fn answer(answer : Json) -> Unit {
  println(answer.stringify())
}

///|
/// Refuses: prints `{"error": "<message>"}` on stdout, the one JSON object
/// of a refused command, and exits 1.
pub fn[T] refuse(message : String) -> T {
  answer({ "error": Json::string(message) })
  @env.exit(1)
}

///|
/// Prints help, Markdown as the manual wrote it, on stdout. Help is the one
/// answer that is not JSON.
pub fn markdown(text : String) -> Unit {
  println(text.strip_suffix("\n").unwrap_or(text[:]))
}
