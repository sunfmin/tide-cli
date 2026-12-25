///|
/// The most plans a store keeps.
const MAX_PLANS : Int32 = 10

///|
/// Who runs a command: the agent.
let by_the_agent : String = "Run by the agent"

///|
/// `plans`' commands, each answering its help.
enum Command {
  Create
  List
  Help
  Serve
}

///|
/// Every command, in the order the manual lists them.
fn Command::all() -> Array[Command] {
  [Create, List, Help, Serve]
}

///|
impl @help.Command for Command with fn help(self) {
  match self {
    Create =>
      @help.CommandHelp::new(
        "create",
        group=by_the_agent,
        text=(
          #|Creates a plan.
          #|
          #|Answers `{"plan": "<name>"}`. It may refuse:
          #|
          #|{table:refusal}
        ),
        args=[@help.Arg::positional("name", help="The plan's name.")],
      )
    List =>
      @help.CommandHelp::new(
        "list",
        group=by_the_agent,
        text="Lists every plan.",
        args=[
          @help.Arg::option(
            "format",
            help="How the list is written.",
            default="plain",
            values=[
              ("plain", "The answer itself."),
              ("markdown", "A Markdown table."),
            ],
          ),
        ],
      )
    Help =>
      @help.CommandHelp::new(
        "help",
        group=by_the_agent,
        text=(
          #|Shows one topic of this manual, or all of it.
          #|
          #|`plans help sign-in` shows [how to sign in](help:sign-in).
        ),
        args=[
          @help.Arg::positional(
            "topic",
            help="The topic, such as `sign-in`.",
            required=false,
          ),
        ],
      )
    Serve =>
      @help.CommandHelp::new(
        "serve",
        group="Run by the operator",
        text=(
          #|Serves the plans to the team.
          #|
          #|Run it once, where the store is; it answers until stopped.
        ),
      )
  }
}

///|
/// Why `plans` refused a request.
enum Refusal {
  NameTaken
  OverLimit
}

///|
fn Refusal::all() -> Array[Refusal] {
  [NameTaken, OverLimit]
}

///|
impl @help.Table for Refusal with fn code(self) {
  match self {
    NameTaken => "name_taken"
    OverLimit => "over_limit"
  }
}

///|
impl @help.Table for Refusal with fn help(self) {
  match self {
    NameTaken => "The name is taken by another plan."
    OverLimit => "There are {const:MAX_PLANS} plans already: remove one first."
  }
}

///|
/// How to sign in: a topic of the manual.
let sign_in : @help.Topic = @help.Topic::new(
  "sign-in",
  (
    #|Run `plans login` once; it keeps the token in the keychain.
    #|
    #|Every command refuses with `not_signed_in` until then.
  ),
)

///|
/// `plans`' manual, assembled from the help written on each type.
fn manual() -> @help.Help[Command] {
  @help.Help::new(
    "plans",
    text=(
      #|Keeps plans for a team, at most {const:MAX_PLANS}.
      #|
      #|Every command answers in words, and in one JSON object with `--json`. Run `plans list` first.
    ),
    args=[
      @help.Arg::option(
        "store",
        help="Where the store is.",
        value_name="PATH",
        default="./plans",
        env="PLANS_STORE",
      ),
    ],
    commands=Command::all(),
  )
  .topic(sign_in)
  .table("refusal", Refusal::all())
  .constant("MAX_PLANS", MAX_PLANS)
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
/// Prints `answer`, in words, or its one JSON object when the arguments ask
/// for `--json`, and exits with `code`.
fn finish(answer : Json, code~ : Int32 = 0) -> Unit {
  if manual().json(@env.args()[1:].to_owned()) {
    @output.answer(answer)
  } else {
    @output.words(@help.words(answer))
  }
  if code != 0 {
    @env.exit(code)
  }
}

///|
/// Refuses, saying `why`: exit 1.
fn refuse(why : String) -> Unit {
  finish({ "error": Json::string(why) }, code=1)
}

///|
/// Runs `command`, printing its one answer.
fn run(
  manual : @help.Help[Command],
  command : Command,
  args : @argparse.Matches,
) -> Unit {
  match command {
    Create => {
      let name = value(args, "name")
      // A stand-in store: it always holds the plan `inbox`.
      if name == "inbox" {
        return refuse(
          "\{@help.Table::code(NameTaken)}: the name `inbox` is taken by another plan",
        )
      }
      finish({ "plan": Json::string(name) })
    }
    List =>
      if value(args, "format") == "markdown" {
        @output.markdown("| plan |\n| --- |\n| inbox |\n")
      } else {
        finish({
          "store": Json::string(value(args, "store")),
          "plans": [Json::string("inbox")],
        })
      }
    Help => {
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
    Serve => finish({ "serving": true })
  }
}

///|
fn main {
  let manual = manual()
  let argv = @env.args()
  match manual.parse(argv[1:].to_owned(), env=@env.get_env_vars()) {
    Answer(text) => @output.markdown(text)
    Refused(why) => refuse(why)
    Run(command, args) => run(manual, command, args)
  }
}
