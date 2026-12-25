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
/// The options that ask a subcommand for its help, not to work: each tool a
/// step names (moon, the fits, tide-cli) answers both with its help and
/// exits 0.
let helps : Array[String] = ["--help", "-h"]

///|
/// Whether `args`, the words after a subcommand, ask it for its help: one
/// of `helps` among its options, before any `--`, after which a word is an
/// argument.
fn asks_help(args : ArrayView[String]) -> Bool {
  for w in args {
    if w == "--" {
      return false
    }
    if helps.contains(w) {
      return true
    }
  }
  false
}

///|
/// How `script` holds `step`, its words: a simple command runs it when its
/// program is `step`'s first word (by its last path part), its next word
/// `step`'s second, and every further word of `step` among the rest, other
/// words allowed but no option asking its help (`asks_help`). A command
/// naming it otherwise is a wrapper (a variable as its program, or the
/// step's words handed to another program) unless it prints them or asks
/// the program its version or help.
fn held(script : String, step : String) -> Held {
  // Every step has a program and a subcommand, then any words it needs.
  let want = step.split(" ").map(w => w.to_owned()).collect()
  let (tool, sub) = (want[0], want[1])
  let mut printed : String? = None
  let mut probed : String? = None
  // Asked the step's own help: what it does in place of the step, so said
  // before a version asked.
  let mut helped : String? = None
  // The step without a word it needs: run, but not as the step.
  let mut short : String? = None
  let mut wrapped : String? = None
  for command in simple_commands(script) {
    let words = program(command)
    guard words.length() > 1 else { continue }
    let line = words.join(" ")
    let first = basename(words[0])
    if first == basename(tool) {
      let help = words[1] == sub && asks_help(words[2:])
      if words[1] == sub &&
        !help &&
        want[2:].iter().all(w => words[2:].contains(w)) {
        return Runs
      }
      if words[1] == sub && !help {
        short = Some(line)
      } else if help && helped is None {
        helped = Some(line)
      } else if probes.contains(words[1]) && probed is None {
        probed = Some(line)
      }
      continue
    }
    let names = words.iter().any(w => w.contains(tool)) &&
      words.iter().any(w => w.contains(sub))
    if printers.contains(first) {
      if names && printed is None {
        printed = Some(line)
      }
    } else if (names || (words[0].has_prefix("$") && words.contains(sub))) &&
      wrapped is None {
      wrapped = Some(line)
    }
  }
  let asked = if helped is Some(_) { helped } else { probed }
  if short is Some(line) {
    return Lacks(": it runs `\{line}`, without all of it")
  }
  match (wrapped, printed, asked) {
    (Some(line), _, _) => Wrapped(line)
    (None, Some(line), _) => Lacks(": it only prints it (`\{line}`)")
    (None, None, Some(line)) => Lacks(": it only asks `\{line}`")
    (None, None, None) => Lacks("")
  }
}
