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
/// The tool's repository `--dir` names, `.` when not given.
fn tool_dir(args : @argparse.Matches) -> String {
  match value(args, "dir") {
    "" => "."
    dir => dir
  }
}

///|
/// Answers `upgrade`, or `add` when given a capability: what it wrote and
/// left, or its refusal, exit 1.
async fn upgrade(args : @argparse.Matches, capability? : String) -> Unit {
  let dir = tool_dir(args)
  let dry_run = args.flags.get("dry-run") is Some(true)
  let answer = match capability {
    Some(capability) => {
      let strict = args.flags.get("strict") is Some(true)
      @setup.add(capability, dir, dry_run~, strict~)
    }
    None => @setup.upgrade(dir, dry_run~)
  }
  let json = ToJson::to_json(answer)
  // What it never writes, slimfit's setup, named as still missing.
  let json = match (answer, json) {
    (Upgraded(_), Object(fields)) => {
      let more = @drift.missing(@setup.read(dir), @setup.slimfit(dir))
      if more is Object(more) {
        for key, value in more {
          fields[key] = value
        }
      }
      Json::object(fields)
    }
    _ => json
  }
  @output.answer(json)
  if answer is Refused(_) {
    @env.exit(1)
  }
}

///|
/// The scan of the tool `--dir` names, `.` when not given, which `doctor`
/// and `next` both answer: agent-cli's newest commit read for tide-cli's
/// own repository alone, and slimfit's setup as `slimfit doctor` judges it.
async fn drift(args : @argparse.Matches) -> @drift.Scan {
  let dir = tool_dir(args)
  let files = @setup.read(dir)
  let newest = if @drift.is_tide_cli(files) {
    Some(@setup.newest_agent_cli())
  } else {
    None
  }
  @drift.scan(files, newest_agent_cli=newest, slimfit=@setup.slimfit(dir))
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
    Run(Upgrade, args) => upgrade(args)
    Run(Add, args) => upgrade(args, capability=value(args, "capability"))
    Run(Doctor, args) => @output.answer(@drift.doctor(drift(args)))
    Run(Moon, _) =>
      match @setup.moon() {
        Ok(toolchain) => @output.answer(toolchain)
        Err(why) => @output.refuse(why)
      }
    Run(Next, args) => {
      let all = args.flags.get("all") is Some(true)
      let strict = args.flags.get("strict") is Some(true)
      let (answer, exit) = @drift.next(
        drift(args),
        by="tide-cli \{version}",
        all~,
        strict~,
      )
      @output.answer(answer)
      if exit != 0 {
        @env.exit(exit)
      }
    }
  }
}
