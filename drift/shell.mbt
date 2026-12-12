///|
/// The simple commands a POSIX shell script holds, each as its words, in
/// order: comments dropped, quotes taken off (a quoted string is one word),
/// a line continued by `\` joined, and the line split at `;`, `&`, `|`, `(`,
/// `)` and newlines. Redirections are dropped. This reads which programs a
/// script names to run; it interprets nothing: no variable, function or
/// condition is followed.
fn simple_commands(script : String) -> Array[Array[String]] {
  let commands : Array[Array[String]] = []
  let words : Array[String] = []
  let word = StringBuilder()
  let mut started = false // a word is open, though it may be empty ("")
  let mut quote : Char? = None
  let mut comment = false
  let mut escaped = false
  fn end_word() {
    if started {
      words.push(word.to_string())
      word.reset()
      started = false
    }
  }

  fn end_command() {
    end_word()
    if !words.is_empty() {
      commands.push(words.copy())
      words.clear()
    }
  }

  for c in script {
    if comment {
      if c == '\n' {
        comment = false
        end_command()
      }
      continue
    }
    if escaped {
      escaped = false
      if c != '\n' {
        word.write_char(c)
        started = true
      }
      continue
    }
    match quote {
      Some(q) =>
        if c == q {
          quote = None
        } else if c == '\\' && q == '"' {
          escaped = true
        } else {
          word.write_char(c)
        }
      None =>
        match c {
          '\'' | '"' => {
            quote = Some(c)
            started = true
          }
          '\\' => escaped = true
          '#' if !started => comment = true
          ' ' | '\t' => end_word()
          '\n' | ';' | '&' | '|' | '(' | ')' => end_command()
          _ => {
            word.write_char(c)
            started = true
          }
        }
    }
  }
  end_command()
  commands.map(dropping_redirections).filter(c => !c.is_empty())
}

///|
/// `words` without its redirections: `>/dev/null`, `2>&1`, or `>` and the
/// word after it.
fn dropping_redirections(words : Array[String]) -> Array[String] {
  let kept = []
  let mut skip = false
  for w in words {
    if skip {
      skip = false
      continue
    }
    let bare = w.trim_start(chars="0123456789")
    if bare.has_prefix(">") || bare.has_prefix("<") {
      // The operator alone takes the next word as its file.
      skip = bare.trim(chars="<>&").is_empty() && !bare.has_suffix("&")
      continue
    }
    kept.push(w)
  }
  kept
}

///|
/// The words that only lead into the command after them: a shell keyword,
/// or a program that runs the rest of its words as a command.
let leading : Array[String] = [
  "if", "then", "else", "elif", "fi", "do", "done", "while", "until", "!", "{", "}",
  "time", "exec", "command", "nice", "env",
]

///|
/// Whether `w` is a shell assignment, `NAME=value`.
fn assignment(w : String) -> Bool {
  guard w.find("=") is Some(eq) && eq > 0 else { return false }
  w[:eq]
  .iter()
  .all(c => c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '_')
}

///|
/// The words of `command` from the program it runs: its leading keywords,
/// assignments and `env`-like programs dropped, and `sh <script>` read as
/// the script run.
fn program(command : Array[String]) -> Array[String] {
  let mut at = 0
  while at < command.length() &&
        (leading.contains(command[at]) || assignment(command[at])) {
    at += 1
  }
  if at + 1 < command.length() &&
    ["sh", "bash", "zsh"].contains(command[at]) &&
    !command[at + 1].has_prefix("-") {
    at += 1
  }
  command[at:].to_owned()
}

///|
/// The last part of a program's path: `slimfit` of `/opt/bin/slimfit`.
fn basename(path : String) -> String {
  match path.rev_find("/") {
    Some(i) => path[i + 1:].to_owned()
    None => path
  }
}

///|
/// How a script holds a step, `program subcommand [word…]`: it runs it, or
/// only through a wrapper tide-cli does not read, or it does not, saying how
/// it names it instead.
priv enum Held {
  Runs
  Wrapped(String)
  Lacks(String)
}

///|
/// The programs that print or do nothing with their words.
let printers : Array[String] = ["echo", "printf", ":", "true"]

///|
/// The words that ask a program about itself, not to work.
let probes : Array[String] = [
  "--version", "-V", "version", "--help", "-h", "help",
]

///|
/// How `script` holds `step`, its words: a simple command runs it when its
/// program is `step`'s first word (by its last path part), its next word
/// `step`'s second, and every further word of `step` among the rest, other
/// words allowed. A command naming it otherwise is a wrapper (a variable as
/// its program, or the step's words handed to another program) unless it
/// prints them or asks the program its version.
fn held(script : String, step : String) -> Held {
  let want = step.split(" ").map(w => w.to_owned()).collect()
  let mut printed : String? = None
  let mut probed : String? = None
  let mut wrapped : String? = None
  for command in simple_commands(script) {
    let words = program(command)
    guard !words.is_empty() else { continue }
    let line = words.join(" ")
    let first = basename(words[0])
    if first == basename(want[0]) {
      if words.length() >= want.length().min(2) &&
        (want.length() < 2 || words[1] == want[1]) &&
        want[2:].iter().all(w => words[2:].contains(w)) {
        return Runs
      }
      if words.length() > 1 && probes.contains(words[1]) {
        if probed is None {
          probed = Some(line)
        }
      }
      continue
    }
    let names = words.iter().any(w => w.contains(want[0])) &&
      (want.length() < 2 || words.iter().any(w => w.contains(want[1])))
    if printers.contains(first) {
      if names {
        if printed is None {
          printed = Some(line)
        }
      }
    } else if words[0].has_prefix("$") &&
      want.length() > 1 &&
      words.contains(want[1]) {
      if wrapped is None {
        wrapped = Some(line)
      }
    } else if names {
      if wrapped is None {
        wrapped = Some(line)
      }
    }
  }
  match (wrapped, printed, probed) {
    (Some(line), _, _) => Wrapped(line)
    (None, Some(line), _) => Lacks(": it only prints it (`\{line}`)")
    (None, None, Some(line)) => Lacks(": it only asks `\{line}`")
    (None, None, None) => Lacks("")
  }
}
