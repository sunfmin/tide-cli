///|
/// Answers `help`: the index with no topic, else the topic, `all` the whole
/// manual. A topic that does not exist is refused, naming those that do.
fn help(manual : @help.Help[@rules.Command], args : @argparse.Matches) -> Unit {
  let topic = value(args, "topic")
  let answer = try {
    if topic == "" {
      manual.index()
    } else {
      manual.topic_help(topic)
    }
  } catch {
    Faults(faults) => @output.refuse(faults.join("; "))
  }
  @output.markdown(answer)
}

///|
/// The one value an argument was given; empty when it was given none.
fn value(args : @argparse.Matches, name : String) -> String {
  match args.values.get(name) {
    Some([value, ..]) => value
    _ => ""
  }
}

///|
/// Answers `new`: the files it wrote and its findings, or its refusal, exit
/// 1.
async fn new(args : @argparse.Matches) -> Unit {
  let name = value(args, "name")
  let dir = match value(args, "dir") {
    "" => "./\{name}"
    dir => dir
  }
  let dry_run = args.flags.get("dry-run") is Some(true)
  let answer = @setup.new(name, dir~, dry_run~)
  @output.answer(ToJson::to_json(answer))
  if answer is Refused(_) {
    @env.exit(1)
  }
}

///|
/// The tool `--dir` names, `.` when not given: its findings, and what
/// could not be checked.
async fn drift(
  args : @argparse.Matches,
) -> (Array[@drift.Finding], Array[String]) {
  let dir = match value(args, "dir") {
    "" => "."
    dir => dir
  }
  let files = @setup.read(dir)
  let unchecked = []
  let newest = if @drift.is_tide_cli(files) {
    match @setup.newest_agent_cli() {
      Ok(commit) => Some(commit)
      Err(why) => {
        unchecked.push("agent_cli: \{why}")
        None
      }
    }
  } else {
    None
  }
  (@drift.findings(files, newest_agent_cli=newest), unchecked)
}

///|
/// Entry point of the tide-cli binary: its manual parses argv and answers.
async fn main {
  let manual = @rules.manual()
  let argv = @env.args()[1:].to_owned()
  if argv == ["--version"] {
    @output.markdown("tide-cli \{version}")
    return
  }
  match manual.parse(argv, env=@env.get_env_vars()) {
    Answer(text) => @output.markdown(text)
    Refused(why) => @output.refuse(why)
    Run(Help, args) => help(manual, args)
    Run(New, args) => new(args)
    Run(Doctor, args) => {
      let (findings, unchecked) = drift(args)
      @output.answer(@drift.doctor(findings, unchecked~))
    }
    Run(Next, args) => {
      let all = args.flags.get("all") is Some(true)
      @output.answer(@drift.next(drift(args).0, by="tide-cli \{version}", all~))
    }
  }
}
