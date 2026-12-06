///|
/// The most options a command takes of its own, its positional arguments,
/// the global options it inherits and its field flags aside.
const MAX_OPTIONS : Int32 = 9

///|
/// Where a topic's Markdown comes from.
#derive(Eq, Debug)
pub enum Source {
  /// agent-cli's own file, read whole at the commit `.agent-cli-rev` pins:
  /// a topic that holds for MoonBit as it is and names no Rust.
  AgentCli
  /// tide-cli's own, the rule in its MoonBit form.
  TideCli
}

///|
/// Each topic, in the order the manual lists them: its name, where its
/// Markdown comes from, and the Markdown, embedded when the package is built
/// from `agent-cli/<name>.md` or `topics/<name>.md`.
pub fn topics() -> Array[(String, Source, String)] {
  [
    ("beliefs", AgentCli, md_beliefs),
    ("packages", TideCli, md_packages),
    ("prove", TideCli, md_prove),
    ("output", TideCli, md_output),
    ("compose", TideCli, md_compose),
    ("manual", TideCli, md_manual),
    ("state", TideCli, md_state),
    ("handle", TideCli, md_handle),
    ("capabilities", TideCli, md_capabilities),
    ("database", TideCli, md_database),
    ("serve", TideCli, md_serve),
    ("jobs", TideCli, md_jobs),
    ("streams", TideCli, md_streams),
    ("sessions", TideCli, md_sessions),
    ("operators", TideCli, md_operators),
    ("support", TideCli, md_support),
    ("alignment", TideCli, md_alignment),
    ("every-tool", TideCli, md_every_tool),
    ("tests", TideCli, md_tests),
    ("diagnose", TideCli, md_diagnose),
    ("gate", TideCli, md_gate),
    ("words", AgentCli, md_words),
    ("checklist", TideCli, md_checklist),
  ]
}

///|
/// The words that name Rust or its tools. A topic read whole from agent-cli
/// names none of them, and neither does a topic of tide-cli's own, so no
/// topic tells a MoonBit tool's reader to run cargo.
let rust_words : Array[String] = [
  "cargo", "crate", "Crate", "Flux", "flux", "clap", "serde", "Rust", "rustup", "proptest",
  "build.rs",
]

///|
/// The words of `rust_words` that `text` names.
pub fn rust_named(text : String) -> Array[String] {
  rust_words.filter(word => text.contains(word))
}

///|
/// `tide-cli`'s commands.
pub enum Command {
  Help
}

///|
impl @help.Command for Command with fn help(self) {
  match self {
    Help =>
      @help.CommandHelp::new(
        "help",
        group="Run by the agent",
        text=(
          #|Shows one topic of this manual, or all of it.
          #|
          #|Run `tide-cli help all` before you design or change a tool: it prints every rule, in the order to read them. `tide-cli help <topic>` prints one, such as [the output contract](help:output). It reads nothing and writes nothing. It answers Markdown, not JSON; a topic that does not exist is refused, `{"error": "…"}` naming those that do, with exit 1.
        ),
        args=[
          @help.Arg::positional(
            "topic",
            help="The topic, or `all` for the whole manual; none answers the index.",
            required=false,
          ),
        ],
      )
  }
}

///|
/// `tide-cli`'s own text: what it is, what to run first, and its one
/// departure from the output contract.
let text : String =
  #|How every command-line tool (CLI) written in MoonBit is built here: read first by an AI agent, with pure packages proved by `moon prove`, a thin effect package, help as the only manual, one JSON object on stdout, no state in the process.
  #|
  #|An agent knows a tool by three things: its `--help`, its stdout, its exit code. Those are the interface, and every rule in this manual exists to make them trustworthy. Each topic below is one part of the rules: run `tide-cli help <topic>` for one, or `tide-cli help all` for every one, in the order to read them, before you design or change a tool. Run `tide-cli help --help` first.
  #|
  #|`tide-cli` answers its help in Markdown on stdout rather than as a JSON object: the one exception it makes to [the output contract](help:output). A refusal is one JSON object, `{"error": "…"}`, and exit 1. Its skill is this whole manual, not a few lines sending the agent here, so an agent without the tool installed still has every rule.
  #|
  #|The rules are agent-cli's, the same rules for a tool written in Rust: where a rule holds for MoonBit as agent-cli words it, its topic is agent-cli's text; otherwise it is the rule in its MoonBit form. tide-cli does not set a tool up yet: `new`, `doctor`, `next`, `upgrade`, `add` and the capabilities' runtime come after this manual, so a tool is set up by hand, by these rules. How a tool is released is not decided yet, so this manual has no release topic.

///|
/// `tide-cli`'s manual: its own text, its commands, and every rule as a
/// topic, in the order to read them.
pub fn manual() -> @help.Help[Command] {
  let help = @help.Help::new("tide-cli", text~, commands=[Help])
  for topic in topics() {
    help.topic(@help.Topic::new(topic.0, topic.2)) |> ignore
  }
  help.constant("MAX_OPTIONS", MAX_OPTIONS)
}

///|
/// What the skill says of itself above the manual: its name, and when an
/// agent loads it.
let front_matter : String =
  #|---
  #|# Generated from `tide-cli help all`; never edit it by hand: change the help, then run `TIDE_CLI_SKILL=write moon test --target native rules`.
  #|name: tide-cli
  #|description: How every command-line tool (CLI) written in MoonBit is built here — read first by an AI agent, with pure packages proved by `moon prove`, a thin effect package, help as the only manual, one JSON object on stdout, no state in the process. Use whenever the user wants to build or design a CLI or command-line tool in MoonBit, wants a new subcommand of one, or is deciding such a CLI's output, errors or help. Load it together with any general design skill, since it fixes the structure those leave open.
  #|---
  #|

///|
/// `skills/tide-cli/SKILL.md`: its front matter, then the whole manual.
pub fn skill() -> String raise @help.Faults {
  front_matter + "\n" + manual().manual()
}
