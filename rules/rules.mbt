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
  New
  Upgrade
  Add
  Doctor
  Next
  Help
}

///|
impl @help.Command for Command with fn help(self) {
  match self {
    New =>
      @help.CommandHelp::new("new", group="Run by the agent", text=new_text, args=[
        @help.Arg::positional(
          "name",
          help="The tool's name: its module's and its binary's, such as `plans`.",
        ),
        @help.Arg::option(
          "dir",
          help="Where to write it, a directory that is missing or empty; `./<name>` when not given.",
          value_name="PATH",
        ),
        @help.Arg::flag(
          "dry-run",
          help="Writes nothing and runs nothing: decides as the command would, and answers what it would write.",
        ),
      ])
    Upgrade =>
      @help.CommandHelp::new(
        "upgrade",
        group="Run by the agent",
        text=upgrade_text,
        args=[dir_arg, dry_run_arg],
      )
    Add =>
      @help.CommandHelp::new("add", group="Run by the agent", text=add_text, args=[
        @help.Arg::positional(
          "capability",
          help="The capability: one of {const:CAPABILITIES}.",
        ),
        dir_arg,
        dry_run_arg,
      ])
    Doctor =>
      @help.CommandHelp::new(
        "doctor",
        group="Run by the agent",
        text=doctor_text,
        args=[dir_arg],
      )
    Next =>
      @help.CommandHelp::new("next", group="Run by the agent", text=next_text, args=[
        dir_arg,
        @help.Arg::flag(
          "all",
          help="Every task, not only the first: what factorium's idle runs read.",
        ),
      ])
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
  #|The rules are agent-cli's, the same rules for a tool written in Rust: where a rule holds for MoonBit as agent-cli words it, its topic is agent-cli's text; otherwise it is the rule in its MoonBit form. `tide-cli new` sets a tool up whole, its gate green as written; `tide-cli upgrade` brings it to a newer tide-cli's skeleton, and `add` adds a capability to it, with its runtime; `tide-cli doctor` answers how a tool has drifted from these rules, and `tide-cli next` the same as tasks. How a tool is released is not decided yet, so this manual has no release topic.

///|
/// `tide-cli`'s manual: its own text, its commands, and every rule as a
/// topic, in the order to read them.
pub fn manual() -> @help.Help[Command] {
  let help = @help.Help::new("tide-cli", text~, commands=[
      New,
      Upgrade,
      Add,
      Doctor,
      Next,
      Help,
    ])
    .table("refusal", @skeleton.Refusal::all())
    .table("rule", @drift.Rule::all())
    .constant("MAX_NAME", @skeleton.max_name())
    .constant("SKELETON", @skeleton.VERSION)
    .constant("CAPABILITIES", @skeleton.added())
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

///|
/// What `tide-cli new` does, for its help.
let new_text : String =
  #|Writes a new tool's skeleton: a moon module whose `./gate.sh` is green as written.
  #|
  #|Run it once per tool, before any of its code. It reads whether `--dir` exists and what it holds, and writes there: `core`, a pure package `moon prove` checks, holding the `Request`, the `Answer`, an exit code bounded by its constructor and the refusal codes; `service`, holding `handle`; `cmd/main`, the binary, with one command, `doctor`, and a `--version` that a pre-build stamps from `moon.mod` and git, its help on tide-cli's help package, and a test of the real binary; `help` and `output`, tide-cli's own packages copied as they are; and `gate.sh`, which pins moon as `.moon-version` does and runs `moon fmt --check`, `moon check --deny-warn`, `moon prove`, `moon test`, a release build, `docfit check` and `truefit contract`. Each of these is headed `generated by tide-cli, do not edit`, with the skeleton's version and the hash of what it holds, for `upgrade` later; and tide-cli.toml, unheaded, records the tool's name and the skeleton, {const:SKELETON}, that `upgrade` and `add` read.
  #|
  #|It also writes seeds, the tool's own from the start, never headed: `moon.mod`, `.moon-version`, `.gitignore`, `factorium.toml` (`[gate]` running `./gate.sh` with docfit's baseline `regenerated`, and `[idle]` running the fits' and `tide-cli next --all`), `truefit.toml`, `README.md` and `skills/<name>/SKILL.md`, which sends an agent to `<name> --help`.
  #|
  #|Then, in `--dir`, it runs `git init` (branch `main`), `docfit init` and `truefit promise`, and stages every file, committing none. It takes no step outside the machine: no push, no repository, no factorium checkout. Run the tool's `./gate.sh` next, then add its commands by the pattern of `doctor`.
  #|
  #|It answers `{"written": ["<dir>/moon.mod", …], "findings": [{"finding": "…", "fix": "…"}]}`: every file it wrote, and what the new tool still lacks, each with its fix: the README and the skill to fill in; a moon at `$HOME/.moon/bin` other than the one `.moon-version` pins; and each program it ran that failed or is missing, with what to run by hand. With `--dry-run` it writes nothing and runs none of the programs, and answers the same but for what they would find.
  #|
  #|It may refuse, naming every fault at once, writing nothing, and exiting 1 with `{"error": "…", "faults": [{"code": "…", "message": "…", "fix": "…"}]}`, each code one of:
  #|
  #|{table:refusal}

///|
/// `--dir`, the tool `upgrade`, `add`, `doctor` and `next` read.
let dir_arg : @help.Arg = @help.Arg::option(
  "dir",
  help="The tool's repository; `.` when not given.",
  value_name="PATH",
)

///|
/// `--dry-run` of `upgrade` and `add`.
let dry_run_arg : @help.Arg = @help.Arg::flag(
  "dry-run",
  help="Writes nothing: decides as the command would, and answers what it would write.",
)

///|
/// What `tide-cli upgrade` does, for its help.
let upgrade_text : String =
  #|Brings a tool `tide-cli new` made to this tide-cli's skeleton, {const:SKELETON}.
  #|
  #|It reads the tool's repository at `--dir`, `.` when not given, and its tide-cli.toml, which names the tool and the skeleton that made it. Each file of the skeleton (the binary's and the pure and effect packages' files, `gate.sh`, `scripts/version.sh`, and the copies of tide-cli's own `help/` and `output/`) that is missing, or still headed `generated by tide-cli, do not edit` with the hash of what it holds but not as this skeleton writes it, it rewrites whole as `tide-cli new` writes it now; then it raises tide-cli.toml's `skeleton` to this one's. A file whose header line the tool deleted is the tool's own, and one edited under its header is neither the skeleton's nor the tool's: it never writes either, and names each, with why and its fix. It never writes a seed (`moon.mod`, `.moon-version`, `factorium.toml`, `README.md`, …). Each file is written beside itself, then moved over it, tide-cli.toml last, so a kill midway leaves a tool the next run finishes. Run again, it writes nothing more.
  #|
  #|It answers `{"written": [{"path": "<dir>/gate.sh", "why": "…"}], "left": [{"path": "…", "why": "…", "fix": "…"}]}`, nothing written when the tool is current. With `--dry-run` it writes nothing and answers the same. It may refuse, writing nothing and exiting 1 with `{"error": "…", "faults": [{"code", "message", "fix"}]}`, the codes `no_skeleton`, `newer_skeleton` and `bad_name` of `tide-cli new`'s.

///|
/// What `tide-cli add` does, for its help.
let add_text : String =
  #|Adds one capability to a tool `tide-cli new` made: what `upgrade` does, with the capability chosen too.
  #|
  #|tide-cli adds {const:CAPABILITIES}; the others come each with its own layer, and until then `add` refuses them with `unknown_capability`, writing nothing, and a tool builds what it needs by the rules of [capabilities](help:capabilities).
  #|
  #|It records the capability in tide-cli.toml's `capabilities`, which `upgrade` reads after, and writes the skeleton's files as they are with it: `db` ([database](help:database)) writes `db/`, the runtime, tide-cli's own package copied as it is, which opens and migrates the store, runs each read and write in one transaction, keeps the `changes` and answers `db export`; it gives `core` the store's requests, answers and refusals, `service` a `handle` that opens the store at `--db`, and `cmd/main` `--db`, `changes --since` and `db export`. `serve` ([serve](help:serve)) writes `serve/`, the runtime of the server and its client, which listens on loopback, routes each path the manual derives, drains on SIGTERM, logs each request and carries files; it gives `core` the caller's identity, the HTTP status beside each exit code, the largest file and the server's refusals, `service` `serve` and `call`, and `cmd/main` `serve`, `--server` and `help api`. `stream` ([streams](help:streams)) writes `stream/`, a stream's events, `closed` and its run here; it gives `core` `count`, the example stream, and its refusals, `service` a `handle` taking the input and events, and `cmd/main` `count`, with `db` `changes --follow`. It also writes the capability's seeds where missing, for `db` `core/migrations.mbt`, the tool's own list of migration steps, and imports its modules in `moon.mod`, pinned as tide-cli pins them. Adding a capability the tool has is an upgrade.
  #|
  #|It answers as `upgrade` does, and refuses as it does or with `unknown_capability`, every fault at once.

///|
/// What `tide-cli doctor` does, for its help.
let doctor_text : String =
  #|Answers how a MoonBit tool's repository has drifted from these rules, each finding with its fix.
  #|
  #|It reads the repository at `--dir` (`.` when not given) and writes nothing: its `moon.mod`, `moon.pkg` files, sources, scripts, Markdown, `.moon-version` and `.agent-cli-rev`, past `.git`, `_build` and `.mooncakes`. A file headed `generated by tide-cli` is the skeleton's while the hash its header records holds; it is current when it is what this tide-cli's skeleton writes for the tool's name (its module's last part), whatever version its header names. In tide-cli's own repository (module `sunfmin/tide-cli`) it reads agent-cli's newest commit with `git ls-remote` (from `$TIDE_CLI_AGENT_CLI` when set) in place of holding `.agent-cli-rev` to this tide-cli's pin. A tool made by hand is read from the same files. Declared departures are not read yet ([alignment](help:alignment)).
  #|
  #|It answers `{"findings": [{"rule": "…", "finding": "…", "fix": "…", "files": ["…"]}], "counts": {"<rule>": n}, "unchecked": ["…"]}`, exit 0 whatever it finds; `unchecked` names what it could not read, such as agent-cli's newest commit offline. Each rule is one of:
  #|
  #|{table:rule}

///|
/// What `tide-cli next` does, for its help.
let next_text : String =
  #|Answers the drift `tide-cli doctor` finds as tasks, in the form factorium's idle work files.
  #|
  #|It reads what `doctor` reads and writes nothing; tide-cli never files an issue itself. A task is one change that lands alone: one per rule, holding each of its findings. It answers `{"by": "tide-cli <version>", "task": {…} or null, "counts": {"drift-<rule>": n}, "next": "…"}`, the first task alone; with `--all`, `"tasks": […]` in place of `task`, which a tool's `factorium.toml` runs in `[idle]` after `tide-cli --version`. A task has `kind`, `drift-<rule>`, `summary`, `files`, `evidence` (its findings), `steps` (their fixes) and `accept`.
