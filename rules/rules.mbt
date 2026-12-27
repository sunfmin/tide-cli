///|
/// The most options a command takes of its own, its positional arguments,
/// the global options it inherits and its field flags aside.
const MAX_OPTIONS : Int32 = 9

///|
/// Where a part of a topic's Markdown comes from.
#derive(Eq, Debug)
pub enum Source {
  /// agent-cli's common part of the topic, its rules in words that name no
  /// language. Keep the pinned source intact. The manual adapts links
  /// and leaves the workflow to the MoonBit parts.
  AgentCli
  /// tide-cli's own: the topic's MoonBit form after a common part, or the
  /// whole topic where agent-cli's common part holds what a MoonBit tool
  /// does otherwise.
  TideCli
}

///|
/// A topic of the manual: its name, and its parts, in the order the manual
/// answers them.
pub struct Topic {
  name : String
  parts : Array[(Source, String)]
}

///|
/// The topics tide-cli names otherwise than agent-cli does, which a common
/// part links to: agent-cli's name, then tide-cli's.
let agent_cli_names : Array[(String, String)] = [
  ("crates", "packages"),
  ("flux", "prove"),
]

///|
/// agent-cli's name of the topic, which its common part's file has.
pub fn Topic::agent_cli_name(self : Topic) -> String {
  match agent_cli_names.iter().find_first(pair => pair.1 == self.name) {
    Some((theirs, _)) => theirs
    None => self.name
  }
}

///|
/// The pinned manual also describes how its host ran work. Those rules
/// now live in the MoonBit parts. Keep the source whole for the pin check.
fn common_rules(name : String, text : String) -> String {
  let omit = match name {
    "alignment" => ["- The generator's `next --all`"]
    "gate" => ["- A model of the design", "- Where a host runs the gate"]
    "hand-in" => ["## Green gate", "The repo's `gate.sh` defines"]
    _ => return text
  }
  text
  .split("\n")
  .filter(line => !omit.any(prefix => line.has_prefix(prefix)))
  .collect()
  .join("\n")
  .replace(old=" where the host has no promotion stage (below)", new="")
  .replace(old=", at idle.", new=".")
  .replace(old="\n\n\n\n", new="\n\n")
}

///|
/// A topic's parts in order, with links to tide-cli's names.
pub fn Topic::markdown(self : Topic) -> String {
  let parts = self.parts.map(part => {
    let mut text = part.1.trim_end(chars="\n").to_owned()
    if part.0 is AgentCli {
      text = common_rules(self.name, text)
      for pair in agent_cli_names {
        text = text.replace_all(old="(help:\{pair.0})", new="(help:\{pair.1})")
      }
    }
    text
  })
  parts.join("\n\n") + "\n"
}

///|
/// Each topic, in the order the manual lists them, each part embedded when
/// the package is built, from `agent-cli/<agent-cli's name>.md` or `topics/<name>.md`.
pub fn topics() -> Array[Topic] {
  [
    common("beliefs", common_beliefs),
    split("packages", common_crates, md_packages),
    own("prove", md_prove),
    own("output", md_output),
    own("compose", md_compose),
    split("manual", common_manual, md_manual),
    split("state", common_state, md_state),
    split("handle", common_handle, md_handle),
    own("capabilities", md_capabilities),
    split("database", common_database, md_database),
    own("serve", md_serve),
    split("jobs", common_jobs, md_jobs),
    split("streams", common_streams, md_streams),
    split("sessions", common_sessions, md_sessions),
    split("operators", common_operators, md_operators),
    split("support", common_support, md_support),
    own("converge", md_converge),
    split("alignment", common_alignment, md_alignment),
    split("every-tool", common_every_tool, md_every_tool),
    split("tests", common_tests, md_tests),
    split("diagnose", common_diagnose, md_diagnose),
    split("gate", common_gate, md_gate),
    split("hand-in", common_hand_in, md_hand_in),
    own("release", md_release),
    split("words", common_words, md_words),
    own("checklist", md_checklist),
  ]
}

///|
/// A topic that is agent-cli's common part alone.
fn common(name : String, text : String) -> Topic {
  { name, parts: [(AgentCli, text)], }
}

///|
/// A topic that is agent-cli's common part, then its MoonBit form.
fn split(name : String, common : String, moonbit : String) -> Topic {
  { name, parts: [(AgentCli, common), (TideCli, moonbit)], }
}

///|
/// A topic that is tide-cli's own whole.
fn own(name : String, text : String) -> Topic {
  { name, parts: [(TideCli, text)], }
}

///|
/// The words that name Rust or its tools. No topic's Markdown names one, so
/// none tells a MoonBit tool's reader to run cargo.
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
  Moon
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
        @help.Arg::option(
          "description",
          help="What the tool does for an agent, one English sentence: `moon.mod`'s `description`, the formula's `desc`, held by the release to the rules [release](help:release) gives. Not given, it is left empty, which the gate's release refuses.",
          value_name="TEXT",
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
        @help.Arg::flag(
          "strict",
          help="Refuses `needs_integration`, writing nothing, where it would leave a file of the tool's own that needs integrating by hand: for a run no one reads.",
        ),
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
        @help.Arg::flag("all", help="Show every task."),
        @help.Arg::flag(
          "plan",
          help="Print every task as a ringmaster plan, even with `--json`. With no tasks stdout is empty.",
        ),
        @help.Arg::flag(
          "strict",
          help="Exit {const:UNCHECKED} when the scan is incomplete. With `--plan` this withholds the plan.",
        ),
      ])
    Moon =>
      @help.CommandHelp::new("moon", group="Run by the agent", text=moon_text, args=[])
    Help =>
      @help.CommandHelp::new(
        "help",
        group="Run by the agent",
        text=(
          #|Shows one topic of this manual, or all of it.
          #|
          #|Run `tide-cli help all` before you design or change a tool: it prints every rule, in the order to read them. `tide-cli help <topic>` prints one, such as [the output contract](help:output). It reads nothing and writes nothing. It answers Markdown, with `--json` as without; a topic that does not exist is refused, naming those that do, with exit 1.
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
/// `tide-cli`'s own text: what it is, what to run first, and its
/// exceptions to the output contract.
let text : String =
  #|How every command-line tool (CLI) written in MoonBit is built here: read first by an AI agent, with pure packages proved by `moon prove`, a thin effect package, help as the only manual, answers in words on stdout and in JSON with `--json`, no state in the process.
  #|
  #|An agent knows a tool by three things: its `--help`, its stdout, its exit code. Those are the interface, and every rule in this manual exists to make them trustworthy. Each topic below is one part of the rules: run `tide-cli help <topic>` for one, or `tide-cli help all` for every one, in the order to read them, before you design or change a tool. Run `tide-cli help --help` first.
  #|
  #|`tide-cli` answers in words on stdout, to be read as they are, and with `--json` in one JSON object, for a program ([the output contract](help:output)). Each command's page gives its answer as that object, whose fields its words hold too: a line `<key>: <value>` each. A refusal is an `error:` and a `fix:` line for each fault, with `--json` `{"error": "…", "faults": […]}`, and exit 1 either way. Its help is Markdown and `next --plan` prints a ringmaster plan, even with `--json`. Its skill is this whole manual, not a few lines sending the agent here, so an agent without the tool installed still has every rule.
  #|
  #|This tide-cli writes skeleton {const:SKELETON}: what `new` makes a tool from and `upgrade` brings one to. Which skeleton a tool is on, and what lies between: [alignment](help:alignment).
  #|
  #|The rules are agent-cli's, the same rules for a tool written in Rust: a topic is agent-cli's rules in words that name no language, then their form in MoonBit, under `In MoonBit`; where agent-cli's words hold what a MoonBit tool does otherwise, the topic is its MoonBit form alone. One director coordinates work with `ringmaster` in one directory on one branch, runs the gate once and pushes the default branch when green ([hand-in](help:hand-in)). Release only when the owner asks ([release](help:release)). Which tool left an entry in `~/.cache/<tool>-scratch`, `$TMPDIR` or `/tmp` (`tide-cli-new.…`, `x-db.…`) its name says: [gate](help:gate).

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
      Moon,
      Help,
    ])
    .table("refusal", @skeleton.Refusal::all())
    .table("rule", @drift.Rule::all())
    .constant("MAX_NAME", @skeleton.max_name())
    .constant("SKELETON", @skeleton.VERSION)
    .constant("TRUEFIT", @skeleton.TRUEFIT)
    .constant("UNCHECKED", @drift.UNCHECKED)
  for constant in @skeleton.catalogue_constants() {
    help.constant(constant.0, constant.1) |> ignore
  }
  for topic in topics() {
    help.topic(@help.Topic::new(topic.name, topic.markdown())) |> ignore
  }
  // `///|`, which separates blocks, is `moon fmt`'s to write, not the reader's.
  let example = example_verbs.replace_all(old="///|\n", new="")
  help
  .constant("MAX_OPTIONS", MAX_OPTIONS)
  .constant("EXAMPLE_VERBS", example.trim_end(chars="\n"))
  .constant(
    "EXAMPLE_REQUEST",
    example_request.replace_all(old="///|\n", new="").trim_end(chars="\n"),
  )
  .constant("HELP_INTERFACE", help_interface.trim())
  .constant("SKILL", seed("<tool>", "skills/<tool>/SKILL.md").trim())
}

///|
/// What `path` holds in the tool `name` that `tide-cli new` writes.
fn seed(name : String, path : String) -> String {
  for file in @skeleton.files(name) {
    if file.0 == path {
      return file.1
    }
  }
  abort("the skeleton writes no \{path}")
}

///|
/// What the skill says of itself above the manual: its name, and when an
/// agent loads it.
let front_matter : String =
  #|---
  #|# Generated from `tide-cli help all`; never edit it by hand: change the help, then run `TIDE_CLI_SKILL=write moon test --target native rules`.
  #|name: tide-cli
  #|description: Use when a task builds, designs, changes or fixes a CLI or command-line tool written in MoonBit (a repo with a `tide-cli.toml` holds one), be it a new tool, a new or changed subcommand, or its output, errors, help, `doctor`, tests, `gate.sh` or release. How every command-line tool (CLI) written in MoonBit is built here — read first by an AI agent, with pure packages proved by `moon prove`, a thin effect package, help as the only manual, answers in words on stdout and in JSON with `--json`, no state in the process. Load it together with any general design skill, since it fixes the structure those leave open.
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
  #|Run it once per tool, before any of its code. It reads whether `--dir` exists and what it holds, and writes there: `core`, a pure package `moon prove` checks, holding the `Request`, the `Answer`, an exit code bounded by its constructor and the refusal codes; `service`, holding `handle`; `cmd/main`, the binary, with one command, `doctor`, and a `--version` that a pre-build stamps from `moon.mod` and git, its help on tide-cli's help package, and a test of the real binary; `help`, `output`, `packaging/release.sh` and `.github/workflows/release.yml`, tide-cli's own, copied as they are; and `gate.sh`, as [gate](help:gate) says. Each of these is headed by one comment line, `tide-cli skeleton <version>, <hash>: tide-cli upgrade rewrites this file while the hash matches the rest of it; delete this line to keep your edits.`, in the file's comment (`//` or `#`): the skeleton's version and the hash of what it holds, for `upgrade` later; and tide-cli.toml, unheaded, records the tool's name and the skeleton, {const:SKELETON}, that `upgrade` and `add` read.
  #|
  #|It also writes seeds, the tool's own from the start, never headed: `moon.mod`, its `description` the one `--description` gives (never a stock one: given none, it is left empty, which the release refuses, [release](help:release)), `.gitignore`, `slimfit.toml`, `truefit.toml`, `README.md` and `skills/<name>/SKILL.md`, which sends an agent to `<name> --help`.
  #|
  #|Then, in `--dir`, it runs `git init` (branch `main`), `. scripts/moon-path` (which finds, or downloads and installs, the toolchain its gate builds on), `slimfit init`, `docfit init` and `truefit check`, and stages every file, committing none. It creates no remote and pushes nothing. Add commands following the pattern of `doctor`. The `ringmaster` director runs `./gate.sh` once and pushes the default branch when green ([hand-in](help:hand-in)).
  #|
  #|It answers `{"written": ["<dir>/moon.mod", …], "findings": [{"finding": "…", "fix": "…"}]}`: every file it wrote, and what the new tool still lacks, each with its fix: the README and the skill to fill in; the toolchain `scripts/moon-path` could not find or install (its gate builds on MoonBit's default channel's newest, [release](help:release)); and each program it ran that failed or is missing, with what to run by hand. With `--dry-run` it writes nothing and runs none of the programs, and answers the same but for what they would find.
  #|
  #|It may refuse, naming every fault at once, writing nothing, and exiting 1 with `{"error": "…", "faults": [{"code": "…", "message": "…", "fix": "…"}]}` under `--json`, each code one of:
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
  #|It reads the tool's repository at `--dir`, `.` when not given, and its tide-cli.toml, which names the tool and the skeleton that made it. Each file of the skeleton (each file `new` heads, `packaging/release.sh` among them) that is missing, or still headed as the skeleton's (`tide-cli skeleton <version>, <hash>: …`, or the older `generated by tide-cli, …: skeleton <version>, <hash>`, both read) with the hash of what it holds but not as this skeleton writes it, its header among it, it rewrites whole as `tide-cli new` writes it now; then it raises tide-cli.toml's `skeleton` to this one's. A file whose header line the tool deleted is the tool's own, and one edited under its header is neither the skeleton's nor the tool's: it never writes either, and names each under `left`, with why and its fix, which shows how to write the skeleton's outside the repository and compare, never to delete the tool's file. A missing test of such a file (`scratch/scratch_wbtest.mbt` of `scratch/scratch.mbt`: `<file>_test.mbt` or `<file>_wbtest.mbt` beside `<file>.mbt`) it does not write either, as it may not compile against the tool's own, and names under `left`. A file left is no fault: the command still exits 0. It leaves existing seeds (`moon.mod`, `README.md`, …), obsolete configuration and slimfit's baseline alone, with one exception. It adds `setup = ". scripts/moon-path"` to each MoonBit suite of `slimfit.toml` that lacks `setup`, with the seed's comment, so slimfit builds on the gate's toolchain ([gate](help:gate)). Compare seeds with `tide-cli new <name> --dir <scratch>` outside the repository and adopt changes by hand. Each file is written beside itself, then moved over it, tide-cli.toml last, so a kill midway leaves a tool the next run finishes. Run again, it writes nothing more.
  #|
  #|It answers `{"written": [{"path": "<dir>/gate.sh", "why": "…"}], "left": [{"path": "…", "why": "…", "fix": "…", "integrate": false}], "missing": [{"rule": "slimfit", "finding": "…", "fix": "…", "files": ["…"]}], "unchecked": ["…"], "callers": "…"}`, nothing written when the tool is current; `integrate` is `add`'s. `missing` is what it leaves undone of slimfit's setup, as `doctor` finds it, each with its fix; `unchecked`, why slimfit could not be read. `callers`, there only for a tool of a skeleton before 50, whose commands answered JSON alone, says what each program that parses the tool's stdout must do now: pass `--json` ([output](help:output)). With `--dry-run` it writes nothing and answers the same. It may refuse, writing nothing and exiting 1 with `{"error": "…", "faults": [{"code", "message", "fix"}]}`, the codes `no_skeleton`, `newer_skeleton` and `bad_name` of `tide-cli new`'s.

///|
/// What `tide-cli add` does, for its help.
let add_text : String =
  #|Adds one capability to a tool `tide-cli new` made: what `upgrade` does, with the capability chosen too.
  #|
  #|tide-cli adds {const:CAPABILITIES}; others are refused `unknown_capability`, writing nothing, until their layer comes. What a capability brings, `add` adds with it: {const:BRINGS}. What it requires must be added first, or `add` refuses `needs_capability`: {const:REQUIRES}.
  #|
  #|It records the capability in tide-cli.toml's `capabilities`, and writes the skeleton's files as they are with it: the capability's runtime, tide-cli's own package copied as it is with its tests, and its sections of `core`, `service` and `cmd/main`, each as its topic says, which [capabilities](help:capabilities) links. A capability brings those it needs when the tool has not chosen them. It also writes the capabilities' seeds where missing, for `db` `core/migrations.mbt`, the tool's own list of migration steps, for `converge` `core/conditions.mbt`, `service/conditions.mbt` and `service/conditions_wbtest.mbt`, the tool's own conditions with their effects and tests, and imports their modules in `moon.mod`, pinned as tide-cli pins them. Adding a capability the tool has is an upgrade.
  #|
  #|A file of the tool's own that it leaves (`upgrade` says which) may be one the capability changes: the skeleton writes it otherwise with the capability than without, the entry `cmd/main/main.mbt` most often, and the tool's does not hold that change, so the tool may not build until it is integrated by hand. Such a file is under `left` with `"integrate": true`, in the answer of `--dry-run` as in the run's; its fix names the commands that write the skeleton without and with the capability, each in a directory outside the repository, the `diff` between the two files, and the checks to run after: carry the change into the tool's file, never delete it. One the capability leaves as it was, or that already holds the change (every line the change adds, none it takes away), is `"integrate": false`. Under `--strict`, for a run no one reads, it refuses each file to integrate as `needs_integration`, writing nothing, tide-cli.toml neither; a tool with none is added as without it.
  #|
  #|It answers as `upgrade` does, and refuses every fault at once, each as the table of refusals says.

///|
/// What `tide-cli doctor` does, for its help.
let doctor_text : String =
  #|Answers how a MoonBit tool's repository has drifted from these rules, each finding with its fix.
  #|
  #|It reads the repository at `--dir` (`.` when not given) and writes nothing: its `moon.mod`, `moon.pkg` files, sources, scripts, Markdown, `.moon-version`, `.agent-cli-rev`, `slimfit.toml` and `truefit.toml`, past `.git`, `_build` and `.mooncakes`. A file headed `tide-cli skeleton <version>, <hash>: …` (or with the older header tide-cli wrote, which `upgrade` rewrites) is the skeleton's while the hash its header records holds; it is current when it is what this tide-cli's skeleton writes for the tool's name (its module's last part), whatever version its header names. In tide-cli's own repository (module `sunfmin/tide-cli`) it reads agent-cli's newest commit with `git ls-remote` (from `$TIDE_CLI_AGENT_CLI` when set) in place of holding `.agent-cli-rev` to this tide-cli's pin. A tool made by hand is read from the same files. Declared departures are not read yet ([alignment](help:alignment)).
  #|
  #|It runs nothing of the tool's, but asks `slimfit doctor --repo <dir>` whether slimfit is set up, the judgement it reuses: its `no_config`, `bad_config` and `no_baseline` are `slimfit` findings, and the host's (`host_busy`, `tool_missing`, `no_target`) none. A fix takes back the last version git holds of `slimfit.toml` or `.slimfit/baseline.json` (the index, `HEAD`, or before the commit that deleted it, read with `git`); only one never recorded is written anew, the baseline by `slimfit init`, `slimfit.toml` as `tide-cli new` writes it. It rebuilds nothing itself. Where slimfit cannot answer (not installed, no git repository), `unchecked` says so.
  #|
  #|A step of `gate.sh` counts when a command runs it. `doctor` reads each line as the shell's simple commands, comments and quotes taken off, a command running a step when its program (by its last path part) and subcommand begin it and the step's other words are among its own, other arguments allowed. A step only printed (`echo`, `printf`), only asked `--version`, or only asked its help (`--help` or `-h` after its subcommand, before any `--`) is a finding that says so; run elsewhere in the script, it counts. A step only handed to a wrapper it does not read (a variable as the program, `retry slimfit check`, `sh -c '…'`) is `unchecked`, naming how to verify it: run it with a stand-in first on PATH that records its arguments.
  #|
  #|Where a fix shows the skeleton's file, it names the commands that write it in `<scratch>`, a directory outside the repository: `tide-cli new <name>`, then `tide-cli add` each capability tide-cli.toml records, in order, so a capability's file and a file its sections change are written as the tool has them. Where no record or no template says how the skeleton writes a file, it says so and names no command: a capability's file without a record of that capability, or a file of a template this skeleton no longer has.
  #|
  #|It answers `{"findings": [{"rule": "…", "finding": "…", "fix": "…", "files": ["…"]}], "counts": {"<rule>": n}, "unchecked": ["…"]}`, exit 0 whatever it finds; `unchecked` names what it could not read or tell run, such as agent-cli's newest commit offline, slimfit unread, or a step behind a wrapper. Each rule is one of:
  #|
  #|{table:rule}

///|
/// What `tide-cli moon` does, for its help.
let moon_text : String =
  #|Answers the toolchain a tool builds on now, found or installed as `scripts/moon-path` does, wherever it runs.
  #|
  #|It runs the copy of `scripts/moon-path` this tide-cli carries, the one `tide-cli new` writes, so it needs no repository: a check outside a tool, such as an agent's role checking its toolchain, runs this rather than fetching the script. It asks MoonBit's default channel for its pair, uses `$HOME/.moon` where that prints it, else the side-by-side install, installing it when missing, as [release](help:release) says under "The toolchain"; it reads the same environment (`TIDE_CLI_MOONBIT_URL`, `TIDE_CLI_MOON_ROOT`, and a pair already held in `TIDE_CLI_MOON_HOME`, `TIDE_CLI_MOON`, `TIDE_CLI_MOONC`). It changes no shell's `PATH`: to build, source the tool's own `scripts/moon-path`.
  #|
  #|It answers `{"moon": "moon <version> (…)", "moonc": "v<version> (…)", "home": "<MOON_HOME>"}`, what `moon version` and `moonc -v` print and the toolchain's home, as `release.sh moon` prints them inside a tool. When the channel cannot be read or the install fails it refuses, exit 1, `{"error": "…"}` holding what `scripts/moon-path` said, having changed nothing it did not make.

///|
/// What `tide-cli next` does, for its help.
let next_text : String =
  #|Groups the findings of `tide-cli doctor` into one task per rule. Reads the same files, writes nothing and starts no workers.
  #|
  #|For the director in a Rex pane, run this from the tool's repository. Review the plan first with `tide-cli next --plan`. If you give `--dir`, give both commands the same directory.
  #|
  #|```sh
  #|tide-cli next --plan | ringmaster plan --crew 'fix drift' --plan-file -
  #|```
  #|
  #|`--plan` prints all tasks in ringmaster's text format, even with `--json`. Each names the files to read, the findings, the fixes and how to tell the work is done. With no tasks it writes nothing to stdout and exits 0. An incomplete scan reports what it missed on stderr. With `--strict` it withholds the whole plan and exits {const:UNCHECKED} in that case.
  #|
  #|Otherwise the answer is `{"by": "tide-cli <version>", "task": {…} or null, "counts": {"drift-<rule>": n}, "next": "…"}`. With `--all`, `"tasks": […]` replaces the first `task`. A task has `kind` (`drift-<rule>`), `summary`, `files`, `evidence`, `steps` and `accept`. It is done when `doctor` finds no drift of its rule on its files and no `unchecked` entry begins with that rule's code.
  #|
  #|When the scan is incomplete, `next` says what could not be checked and why, even if no task was found. The exit stays 0 unless `--strict` adds `unchecked` and `error` and exits {const:UNCHECKED}. File work left for later as a GitHub issue. tide-cli never files one itself.
