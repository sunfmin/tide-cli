///|
/// Answers `help`: the index with no topic, else the topic, `all` the whole
/// manual. A topic that does not exist is refused, naming those that do.
fn help(manual : @help.Help[@rules.Command], args : @argparse.Matches) -> Unit {
  let topic = match args.values.get("topic") {
    Some([topic, ..]) => topic
    _ => ""
  }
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
/// Entry point of the tide-cli binary: its manual parses argv and answers.
fn main {
  let manual = @rules.manual()
  let argv = @env.args()
  match manual.parse(argv[1:].to_owned(), env=@env.get_env_vars()) {
    Answer(text) => @output.markdown(text)
    Refused(why) => @output.refuse(why)
    Run(Help, args) => help(manual, args)
  }
}
