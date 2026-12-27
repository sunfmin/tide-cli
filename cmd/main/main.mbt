///|
/// Prints `answer`, in words, or its one JSON object when the arguments ask
/// for `--json`, and exits with `code`.
fn finish(answer : Json, code~ : Int32 = 0) -> Unit {
  if @rules.manual().json(@env.args()[1:].to_owned()) {
    @output.answer(answer)
  } else {
    @output.words(@help.words(answer))
  }
  @env.exit(code)
}

///|
/// Refuses, saying `why`: exit 1.
fn refuse(why : String) -> Unit {
  finish({ "error": Json::string(why) }, code=1)
}

///|
/// The exit code of what `new`, `upgrade` and `add` answer: 1 for a refusal.
fn exit_code(answer : @setup.Answer) -> Int32 {
  if answer is Refused(_) {
    1
  } else {
    0
  }
}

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
    Faults(faults) => return refuse(faults.join("; "))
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
  let description = value(args, "description")
  let answer = @setup.new(name, dir~, dry_run~, description~)
  finish(ToJson::to_json(answer), code=exit_code(answer))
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
/// left and what is still missing, or its refusal, exit 1.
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
  finish(ToJson::to_json(answer), code=exit_code(answer))
}

///|
/// Reserve stdout for the plan, including when the scan is incomplete.
async fn plan(scan : @drift.Scan, strict~ : Bool) -> Unit {
  if !scan.unchecked.is_empty() {
    let why = scan.unchecked.join("\n")
    @stdio.stderr.write(@utf8.encode("tide-cli: incomplete scan\n\{why}\n")) catch {
      _ => ()
    }
    if strict {
      @env.exit(@drift.UNCHECKED)
    }
  }
  let text = @drift.plan(scan)
  if text != "" {
    @output.words(text)
  }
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
    Refused(why) => refuse(why)
    Run(Help, args) => help(manual, args)
    Run(New, args) => new(args)
    Run(Upgrade, args) => upgrade(args)
    Run(Add, args) => upgrade(args, capability=value(args, "capability"))
    Run(Doctor, args) => finish(@drift.doctor(@setup.scan(tool_dir(args))))
    Run(Moon, _) =>
      match @setup.moon() {
        Ok(toolchain) => finish(toolchain)
        Err(why) => refuse(why)
      }
    Run(Next, args) => {
      let scan = @setup.scan(tool_dir(args))
      let strict = args.flags.get("strict") is Some(true)
      if args.flags.get("plan") is Some(true) {
        return plan(scan, strict~)
      }
      let all = args.flags.get("all") is Some(true)
      let (answer, exit) = @drift.next(
        scan,
        by="tide-cli \{version}",
        all~,
        strict~,
      )
      finish(answer, code=exit)
    }
  }
}
