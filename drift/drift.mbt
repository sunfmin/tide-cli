///|
/// A rule `doctor` checks: each finding names the one it breaks.
#derive(Eq, Debug)
pub(all) enum Rule {
  Edited
  Skeleton
  Gate
  GateStep
  Tests
  Slimfit
  Idle
  Toolchain
  Release
  Doctor
  Version
  Help
  Output
  Readme
  Skill
  AgentCliRev
  AgentCli
}

///|
/// Every rule, in the order the manual lists them and `doctor` answers them.
pub fn Rule::all() -> Array[Rule] {
  [
    Edited,
    Skeleton,
    Gate,
    GateStep,
    Tests,
    Slimfit,
    Idle,
    Toolchain,
    Release,
    Doctor,
    Version,
    Help,
    Output,
    Readme,
    Skill,
    AgentCliRev,
    AgentCli,
  ]
}

///|
pub impl @help.Table for Rule with fn code(self) {
  match self {
    Edited => "edited"
    Skeleton => "skeleton"
    Gate => "gate"
    GateStep => "gate_step"
    Tests => "tests"
    Slimfit => "slimfit"
    Idle => "idle"
    Toolchain => "toolchain"
    Release => "release"
    Doctor => "doctor"
    Version => "version"
    Help => "help"
    Output => "output"
    Readme => "readme"
    Skill => "skill"
    AgentCliRev => "agent_cli_rev"
    AgentCli => "agent_cli"
  }
}

///|
pub impl @help.Table for Rule with fn help(self) {
  match self {
    Edited =>
      "A file headed as tide-cli's skeleton was edited under its header: the hash its header records no longer holds, so it is neither the skeleton's nor the tool's own."
    Skeleton =>
      "A file headed as the skeleton's, its hash holding, is not what this tide-cli's skeleton writes: an older skeleton (or an older copy of tide-cli's `help/` and `output/`) wrote it, or this skeleton writes no such file."
    Gate => "There is no `gate.sh`, the one definition of \"may land\"."
    GateStep =>
      "`gate.sh` does not run one of the steps [gate](help:gate) names: it lacks it, or only prints it or asks its version or help."
    Tests =>
      "`truefit.toml`'s `[promises] tests` runs `moon test` to list the tests, which `truefit check` runs: the suite again in every gate, and behind a pipe a suite that fails read as a shorter list. The skeleton's `scripts/test-names.sh` lists them from the sources ([gate](help:gate))."
    Slimfit =>
      "slimfit is not set up as `slimfit doctor` judges it: no `slimfit.toml`, one it cannot read, or no `.slimfit/baseline.json`, so the gate's `slimfit check` refuses or holds nothing."
    Idle =>
      "`factorium.toml`'s `[idle] tasks` does not run a `next` that `tide-cli new` writes there, a fit's or tide-cli's, so factorium files none of its tasks."
    Toolchain =>
      "`gate.sh` or an `[idle]` not sourcing `scripts/moon-path`, which names the toolchain, or a `.moon-version` left pinning one nothing reads."
    Release =>
      "No `packaging/release.sh`, no `[cut]` in `factorium.toml`, or `gate.sh` runs no `packaging/release.sh dry`."
    Doctor => "No source of the tool names a command `\"doctor\"`."
    Version =>
      "The binary's `--version` is not stamped: its package has no pre-build writing the version, or no source answers `\"--version\"`."
    Help =>
      "No package imports the help library (`<module>/help`): the help is not the manual."
    Output => "No package imports the output contract (`<module>/output`)."
    Readme => "There is no `README.md`."
    Skill => "There is no `skills/<name>/SKILL.md`."
    AgentCliRev =>
      "The tool's `.agent-cli-rev` names an agent-cli commit other than the one this tide-cli pins (ADR 0003)."
    AgentCli =>
      "In tide-cli's own repository: agent-cli has a commit newer than the one `.agent-cli-rev` pins (ADR 0003)."
  }
}

///|
/// One drift `doctor` found: the rule it breaks, what it found, the line
/// that fixes it, and the files it concerns.
#derive(Eq, Debug)
pub(all) struct Finding {
  rule : Rule
  finding : String
  fix : String
  files : Array[String]
}

///|
pub impl ToJson for Finding with fn to_json(self) {
  {
    "rule": Json::string(@help.Table::code(self.rule)),
    "finding": Json::string(self.finding),
    "fix": Json::string(self.fix),
    "files": Json::array(self.files.map(Json::string)),
  }
}

///|
/// The agent-cli commit this tide-cli pins: its own `.agent-cli-rev`.
fn pinned_agent_cli() -> String {
  agent_cli_rev.trim().to_owned()
}

///|
/// The module tide-cli itself is: its repository is read for a newer
/// agent-cli commit, not held to the pin.
let tide_cli_module : String = "sunfmin/tide-cli"

///|
/// The tool's module, as `moon.mod` names it; empty without one.
fn module_name(files : Map[String, String]) -> String {
  guard files.get("moon.mod") is Some(text) else { return "" }
  for line in text.split("\n") {
    let line = line.trim()
    if line.has_prefix("name") && line.find("\"") is Some(open) {
      let rest = line[open + 1:]
      if rest.find("\"") is Some(close) {
        return rest[:close].to_owned()
      }
    }
  }
  ""
}

///|
/// Whether `files` are tide-cli's own repository's.
pub fn is_tide_cli(files : Map[String, String]) -> Bool {
  module_name(files) == tide_cli_module
}

///|
/// The tool's name: its module's last part, as `new` wrote it.
fn tool_name(files : Map[String, String]) -> String {
  let modname = module_name(files)
  match modname.rev_find("/") {
    Some(i) => modname[i + 1:].to_owned()
    None => modname
  }
}

///|
/// The paths of `files`, in order.
fn paths(files : Map[String, String]) -> Array[String] {
  let paths = files.keys().collect()
  paths.sort()
  paths
}

///|
/// The drift of the tool whose repository holds `files` (each path relative
/// to its root), each finding with its fix. `newest_agent_cli` is
/// agent-cli's newest commit, read for tide-cli's own repository only.
pub fn findings(
  files : Map[String, String],
  newest_agent_cli~ : String?,
  slimfit? : Slimfit,
) -> Array[Finding] {
  checked(files, newest_agent_cli~, slimfit?, unchecked=[])
}

///|
/// The drift `findings` answers, each command it could not tell run or
/// not, a custom wrapper, pushed to `unchecked` with how to verify it.
fn checked(
  files : Map[String, String],
  newest_agent_cli~ : String?,
  slimfit? : Slimfit,
  unchecked~ : Array[String],
) -> Array[Finding] {
  let found = []
  found.push_iter(skeleton_findings(files).iter())
  found.push_iter(gate_findings(files, unchecked).iter())
  found.push_iter(tests_findings(files).iter())
  if slimfit is Some(slimfit) {
    found.push_iter(slimfit_findings(files, slimfit).iter())
  }
  found.push_iter(idle_findings(files, unchecked).iter())
  found.push_iter(release_findings(files).iter())
  found.push_iter(binary_findings(files).iter())
  found.push_iter(document_findings(files).iter())
  found.push_iter(agent_cli_findings(files, newest_agent_cli).iter())
  let ordered = []
  for group in grouped(found) {
    ordered.push_iter(group.1.iter())
  }
  ordered
}

///|
/// The findings of each rule that has any, in the order of `Rule::all`.
fn grouped(findings : Array[Finding]) -> Array[(Rule, Array[Finding])] {
  Rule::all().filter_map(rule => {
    let of_rule = findings.filter(f => f.rule == rule)
    if of_rule.is_empty() {
      None
    } else {
      Some((rule, of_rule))
    }
  })
}

///|
/// Where to get the file at `path` of the tool whose files are `files` as
/// this tide-cli's skeleton writes it, with the capabilities its record
/// holds (`@skeleton.where_written`).
fn fresh(files : Map[String, String], path : String) -> String {
  let recorded = if files.contains(@skeleton.record_path) {
    Some(@skeleton.chosen(files))
  } else {
    None
  }
  @skeleton.where_written(tool_name(files), path, recorded~)
}

///|
/// What heads `text`, the file at `path` as this skeleton writes it, for a
/// fix to show: empty where it writes no such file.
fn heading(path : String, text : String?) -> String {
  match text.map(text => @skeleton.unheaded(path, text)) {
    Some(Some((_, body))) => ", headed `\{@skeleton.header(path, body)}`"
    _ => ""
  }
}

///|
/// The skeleton's files: each headed one edited under its header, or not
/// what this skeleton writes.
fn skeleton_findings(files : Map[String, String]) -> Array[Finding] {
  let name = tool_name(files)
  let current : Map[String, String] = Map([])
  for file in @skeleton.files(name, chosen=@skeleton.chosen(files)) {
    current[file.0] = file.1
  }
  let found = []
  for path in paths(files) {
    guard @skeleton.unheaded(path, files[path]) is Some((header, body)) else {
      continue
    }
    if @skeleton.hash(body) != header.hash {
      found.push({
        rule: Edited,
        finding: "`\{path}` is headed as the skeleton's and was edited under its header",
        fix: "make it the tool's own by deleting its header line, which keeps your edits, or, once nothing of yours in it would be lost, take the skeleton's back: \{fresh(files, path)}\{heading(path, current.get(path))}",
        files: [path],
      })
      continue
    }
    match current.get(path) {
      None if @skeleton.capability_of(name, path) is Some(capability) =>
        found.push({
          rule: Skeleton,
          finding: "`\{path}` is headed as skeleton \{header.version}'s, a file of \{capability}, which \{@skeleton.record_path} does not record",
          fix: fresh(files, path),
          files: [path],
        })
      None =>
        found.push({
          rule: Skeleton,
          finding: "`\{path}` is headed as skeleton \{header.version}'s, and this tide-cli's skeleton \{@skeleton.VERSION} writes no such file",
          fix: "delete it, or make it the tool's own by deleting its header line",
          files: [path],
        })
      Some(text) if text != files[path] => {
        let (unrecorded, record) = if files.contains(@skeleton.record_path) {
          ("", "")
        } else {
          (
            " with no capability, and no \{@skeleton.record_path} records those the tool chose",
            "write \{@skeleton.record_path} holding the tool's `name`, its `skeleton` and the `capabilities` it chose, then ",
          )
        }
        found.push({
          rule: Skeleton,
          finding: "`\{path}` is as skeleton \{header.version} wrote it, not as this tide-cli's skeleton \{@skeleton.VERSION} writes it\{unrecorded}",
          fix: "\{record}run `tide-cli upgrade`, which writes it as this tide-cli does",
          files: [path],
        })
      }
      Some(_) => ()
    }
  }
  found
}

///|
/// The lines of a script that are not comments.
fn commands(script : String) -> Array[String] {
  script
  .split("\n")
  .map(line => line.trim().to_owned())
  .filter(line => !line.has_prefix("#"))
  .collect()
}

///|
/// The steps a gate runs, each as `tide-cli help gate` names it: a line of
/// `gate.sh` runs it when it runs these words, others allowed among them
/// (`held`).
let gate_steps : Array[String] = [
  "moon fmt --check", "moon check --deny-warn", "moon prove", "slimfit check", "moon build --release",
  "docfit check", "truefit check",
]

///|
/// `gate.sh`: there, holding each step, and building on the toolchain
/// `scripts/moon-path` names; and no `.moon-version` left pinning another.
fn gate_findings(
  files : Map[String, String],
  unverified : Array[String],
) -> Array[Finding] {
  let found = []
  if files.contains(".moon-version") {
    found.push({
      rule: Toolchain,
      finding: "`.moon-version` pins a toolchain nothing reads: the gate builds on MoonBit's default channel's, as `scripts/moon-path` names it",
      fix: "delete `.moon-version`, as `tide-cli help release` says under the toolchain",
      files: [".moon-version"],
    })
  }
  guard files.get("gate.sh") is Some(gate) else {
    found.push({
      rule: Gate,
      finding: "there is no `gate.sh`, the one definition of \"may land\"",
      fix: "write `gate.sh` as `tide-cli help gate` says (\{fresh(files, "gate.sh")})",
      files: ["gate.sh"],
    })
    return found
  }
  let lines = commands(gate)
  for step in gate_steps {
    match held(gate, step) {
      Runs => ()
      Wrapped(line) =>
        unverified.push(
          unread(
            GateStep,
            "`gate.sh` runs `\{step}` only through `\{line}`, which tide-cli does not read: run `./gate.sh` with a stand-in `\{step.split(" ").next().unwrap_or("")}` first on PATH that records its arguments, and see `\{step}` recorded",
          ),
        )
      Lacks(how) => {
        let older = step == "truefit check" &&
          lines
          .iter()
          .any(line => {
            line.contains("truefit contract") ||
            line.contains("truefit promise")
          })
        found.push({
          rule: GateStep,
          finding: "`gate.sh` does not run `\{step}`\{how}",
          fix: if older {
            "replace `gate.sh`'s `truefit contract` and any `truefit promise` with `truefit check`, then do each of its `failing` by its `fix` (`truefit check --help`); a `gate.sh` still the skeleton's is rewritten by `tide-cli upgrade`"
          } else {
            "add `\{step}` to `gate.sh` where `tide-cli help gate` places it"
          },
          files: ["gate.sh"],
        })
      }
    }
  }
  if lines.iter().any(line => line.contains(".moon-version")) {
    found.push({
      rule: Toolchain,
      finding: "`gate.sh` reads `.moon-version`: it holds moon to a pin, not to the toolchain `scripts/moon-path` names",
      fix: "take the toolchain lines of the skeleton's `gate.sh` (`tide-cli new <name> --dir <scratch>`, compared), as `tide-cli help release` says under the toolchain",
      files: ["gate.sh"],
    })
  }
  if !lines.iter().any(line => line.trim() == ". scripts/moon-path") {
    found.push({
      rule: Toolchain,
      finding: "`gate.sh` does not source `scripts/moon-path`, which names the toolchain",
      fix: "source `scripts/moon-path` (`. scripts/moon-path`) before `gate.sh`'s first step, as `tide-cli help gate` says",
      files: ["gate.sh"],
    })
  }
  found
}

///|
/// `truefit.toml`'s `[promises] tests`, where a line that is no comment
/// sets it: one that runs `moon test` to list the tests.
fn tests_findings(files : Map[String, String]) -> Array[Finding] {
  let truefit = files.get("truefit.toml").unwrap_or("")
  let runs = commands(truefit).any(line => {
    line.has_prefix("tests") &&
    line[5:].trim_start().has_prefix("=") &&
    line.contains("moon test")
  })
  guard runs else { return [] }
  [
    {
      rule: Tests,
      finding: "`truefit.toml`'s `[promises] tests` runs `moon test` to list the tests: `truefit check` runs the suite again in every gate, and a pipe reads a suite that fails as a shorter list",
      fix: "set `tests = \"scripts/test-names.sh\"` under `[promises]` in `truefit.toml`; `tide-cli upgrade` writes `scripts/test-names.sh` (\{fresh(files, "truefit.toml")})",
      files: ["truefit.toml"],
    },
  ]
}

///|
/// `factorium.toml`'s `[idle] tasks`, where it has one: run by factorium's
/// daemon, whose PATH has no moon, it finds moon only through
/// `scripts/moon-path`.
fn idle_findings(
  files : Map[String, String],
  unverified : Array[String],
) -> Array[Finding] {
  let factorium = files.get("factorium.toml").unwrap_or("")
  guard idle_tasks(factorium) is Some(tasks) else { return [] }
  let found = []
  if !factorium.contains(". scripts/moon-path &&") {
    found.push({
      rule: Toolchain,
      finding: "`factorium.toml`'s `[idle] tasks` does not source `scripts/moon-path`, so slimfit finds no moon under factorium's daemon, whose PATH has none",
      fix: "start `tasks` with `. scripts/moon-path && ` and run `tide-cli upgrade`, which writes `scripts/moon-path` (\{fresh(files, "factorium.toml")})",
      files: ["factorium.toml"],
    })
  }
  for producer in producers(tool_name(files)) {
    let (step, written) = producer
    match held(tasks, step) {
      Runs => ()
      Wrapped(line) =>
        unverified.push(
          unread(
            Idle,
            "`factorium.toml`'s `[idle] tasks` runs `\{step}` only through `\{line}`, which tide-cli does not read: run `tasks` under `/bin/sh -c` with a stand-in `\{step.split(" ").next().unwrap_or("")}` first on PATH that records its arguments, and see `\{step}` recorded",
          ),
        )
      Lacks(how) =>
        found.push({
          rule: Idle,
          finding: "`factorium.toml`'s `[idle] tasks` does not run `\{step}`\{how}, so factorium files none of its tasks",
          fix: "add `\{written}` to `tasks`, after the `--version` lines, as `tide-cli new` writes it (\{fresh(files, "factorium.toml")})",
          files: ["factorium.toml"],
        })
    }
  }
  found
}

///|
/// The `[idle] tasks` command of `factorium.toml`'s text, its quotes taken
/// off; `None` where it has none.
fn idle_tasks(factorium : String) -> String? {
  for line in factorium.split("\n") {
    let line = line.trim()
    guard line.strip_prefix("tasks") is Some(rest) else { continue }
    guard rest.trim_start().strip_prefix("=") is Some(value) else { continue }
    let value = value.trim()
    let value = if value.length() >= 2 &&
      value.has_prefix("\"") &&
      value.has_suffix("\"") {
      value[1:value.length() - 1].replace_all(old="\\\"", new="\"")
    } else {
      value.to_owned()
    }
    return Some(value.to_owned())
  }
  None
}

///|
/// The commands that make tasks in the `[idle] tasks` `tide-cli new` writes
/// for the tool `name`, its one source: each as a step (`<program> next`)
/// and as the template writes it.
fn producers(name : String) -> Array[(String, String)] {
  let factorium = @skeleton.files(name)
    .iter()
    .find_first(f => f.0 == "factorium.toml")
    .map(f => f.1)
    .unwrap_or("")
  let tasks = idle_tasks(factorium).unwrap_or("")
  simple_commands(tasks).filter_map(command => {
    let words = program(command)
    if words.length() > 1 && words[1] == "next" {
      Some(("\{words[0]} next", words.join(" ")))
    } else {
      None
    }
  })
}

///|
/// Where a tool's release script is.
let release_script : String = "packaging/release.sh"

///|
/// The release: `packaging/release.sh`, a `[cut]` in `factorium.toml`
/// running it, and the gate running its `dry`.
fn release_findings(files : Map[String, String]) -> Array[Finding] {
  let found = []
  let name = tool_name(files)
  if !files.contains(release_script) {
    found.push({
      rule: Release,
      finding: "there is no `\{release_script}`, which builds and releases the tool",
      fix: "run `tide-cli upgrade`, which writes it (\{fresh(files, release_script)})",
      files: [release_script],
    })
  }
  let factorium = files.get("factorium.toml").unwrap_or("")
  if !factorium.split("\n").any(line => line.trim() == "[cut]") {
    found.push({
      rule: Release,
      finding: "`factorium.toml` has no `[cut]`, so factorium never releases the tool",
      fix: "add the `[cut]` that `tide-cli new` writes, running `\{release_script} cut $FACTORIUM_VERSION` for the formula `sunfmin/tap/\{name}` (\{fresh(files, "factorium.toml")})",
      files: ["factorium.toml"],
    })
  }
  if files.get("gate.sh") is Some(gate) &&
    held(gate, "\{release_script} dry") is Lacks(_) {
    found.push({
      rule: Release,
      finding: "`gate.sh` does not run `\{release_script} dry`, so a change may land that the cut cannot build",
      fix: "add `\{release_script} dry` to `gate.sh` after the release build, as `tide-cli help gate` places it",
      files: ["gate.sh"],
    })
  }
  found
}

///|
/// The sources of the tool's own: every `.mbt` file but the tests.
fn sources(files : Map[String, String]) -> Array[String] {
  paths(files).filter(path => {
    path.has_suffix(".mbt") &&
    !path.has_suffix("_test.mbt") &&
    !path.has_suffix("_wbtest.mbt")
  })
}

///|
/// The binary's packages: `cmd/main` where there is one, else every package
/// whose `moon.pkg` makes an executable.
fn binaries(files : Map[String, String]) -> Array[String] {
  if files.contains("cmd/main/moon.pkg") {
    return ["cmd/main"]
  }
  paths(files).filter_map(path => {
    guard path.has_suffix("moon.pkg") else { return None }
    let text = files[path]
    if text.contains("kind: \"executable\"") ||
      text.contains("\"is-main\": true") {
      let dir = path[:path.length() - "moon.pkg".length()].to_owned()
      Some(
        if dir.has_suffix("/") {
          dir[:dir.length() - 1].to_owned()
        } else {
          dir
        },
      )
    } else {
      None
    }
  })
}

///|
/// The binary: a `doctor` command, a stamped `--version`, and the help and
/// output packages it is built on.
fn binary_findings(files : Map[String, String]) -> Array[Finding] {
  let found = []
  let sources = sources(files)
  let names = (word : String) => {
    sources.iter().any(p => files[p].contains(word))
  }
  if !names("\"doctor\"") {
    found.push({
      rule: Doctor,
      finding: "no command of the tool is `doctor`",
      fix: "add a `doctor` command that reads everything, changes nothing and names each finding's fix, as `tide-cli help every-tool` says (the one `tide-cli new` writes in cmd/main is its pattern)",
      files: sources.filter(p => p.has_prefix("cmd/")),
    })
  }
  let binaries = binaries(files)
  let stamped = binaries
    .iter()
    .any(dir => {
      let pkg = files.get("\{dir}/moon.pkg").unwrap_or("")
      pkg.contains("pre-build") && pkg.contains("version")
    })
  if !stamped || !names("\"--version\"") {
    let pkgs = binaries.map(dir => "\{dir}/moon.pkg")
    found.push({
      rule: Version,
      finding: if binaries.is_empty() {
        "the tool has no binary package, so no stamped `--version`"
      } else {
        "the binary's `--version` is not stamped by a pre-build of \{binaries.join(", ")}"
      },
      fix: "stamp `--version` from `moon.mod` and git with a pre-build writing `version.mbt`, and answer `--version` from it, as `tide-cli help every-tool` says (`scripts/version.sh` and cmd/main of `tide-cli new` are its pattern)",
      files: if pkgs.is_empty() {
        ["cmd/main/moon.pkg"]
      } else {
        pkgs
      },
    })
  }
  let modname = module_name(files)
  let imports = (pkg : String) => {
    paths(files)
    .iter()
    .any(p => {
      p.has_suffix("moon.pkg") && files[p].contains("\"\{modname}/\{pkg}\"")
    })
  }
  if !imports("help") {
    found.push({
      rule: Help,
      finding: "no package imports `\{modname}/help`, the help library",
      fix: "build the binary's help on tide-cli's help package, `help/` as `tide-cli new` writes it, as `tide-cli help manual` says",
      files: ["help/help.mbt"],
    })
  }
  if !imports("output") {
    found.push({
      rule: Output,
      finding: "no package imports `\{modname}/output`, the output contract",
      fix: "answer through tide-cli's output package, `output/` as `tide-cli new` writes it, as `tide-cli help output` says",
      files: ["output/output.mbt"],
    })
  }
  found
}

///|
/// The documents every tool has: its README and its skill.
fn document_findings(files : Map[String, String]) -> Array[Finding] {
  let found = []
  let name = tool_name(files)
  if !files.contains("README.md") {
    found.push({
      rule: Readme,
      finding: "there is no `README.md`",
      fix: "write `README.md`: what `\{name}` does, where its parts are, how to build and run it (\{fresh(files, "README.md")})",
      files: ["README.md"],
    })
  }
  let skill = "skills/\{name}/SKILL.md"
  if !files.contains(skill) {
    found.push({
      rule: Skill,
      finding: "there is no `\{skill}`",
      fix: "write `\{skill}`, which sends an agent to `\{name} --help` (\{fresh(files, skill)})",
      files: [skill],
    })
  }
  found
}

///|
/// The agent-cli commit: a tool's `.agent-cli-rev` held to this tide-cli's
/// pin; tide-cli's own to agent-cli's newest commit.
fn agent_cli_findings(
  files : Map[String, String],
  newest : String?,
) -> Array[Finding] {
  guard files.get(".agent-cli-rev") is Some(rev) else { return [] }
  let rev = rev.trim().to_owned()
  if is_tide_cli(files) {
    match newest {
      Some(newest) if newest != rev =>
        [
          {
            rule: AgentCli,
            finding: "agent-cli's newest commit is \{newest}; `.agent-cli-rev` pins \{rev}",
            fix: "read agent-cli's changes since \{rev}, then, in a commit of its own, write \{newest} to `.agent-cli-rev`, run `TIDE_CLI_RULES=write moon test --target native rules` and adapt the topics they change",
            files: [".agent-cli-rev"],
          },
        ]
      _ => []
    }
  } else if rev != pinned_agent_cli() {
    [
      {
        rule: AgentCliRev,
        finding: "`.agent-cli-rev` names agent-cli \{rev}; this tide-cli pins \{pinned_agent_cli()}",
        fix: "read agent-cli's rules at \{pinned_agent_cli()} (`tide-cli help all`), bring the tool to them, and write \{pinned_agent_cli()} to `.agent-cli-rev`",
        files: [".agent-cli-rev"],
      },
    ]
  } else {
    []
  }
}

///|
/// The exit of `next --strict` when the scan is incomplete: its own, apart
/// from a refusal's 1.
pub const UNCHECKED : Int32 = 2

///|
/// An entry of a scan's `unchecked`: the code of the rule left unchecked,
/// then why. A task's `accept` reads that code to tell its own rule left
/// unchecked from another's.
fn unread(rule : Rule, why : String) -> String {
  "\{@help.Table::code(rule)}: \{why}"
}

///|
/// What one read of a tool found: its drift, and what it could not check,
/// each with why. `doctor` and `next` answer the same scan.
#derive(Eq, Debug)
pub(all) struct Scan {
  findings : Array[Finding]
  unchecked : Array[String]
}

///|
/// The scan of the tool whose repository holds `files`: its findings, and
/// what it could not check: for tide-cli's own, agent-cli's newest commit
/// where `newest_agent_cli` could not be read (`Err` with why; a tool's own
/// is never read: `None`); slimfit's setup where `slimfit` could not be read
/// (`Err`; `None`, not read); and each step of the gate or `[idle]` run only
/// through a wrapper it does not read.
pub fn scan(
  files : Map[String, String],
  newest_agent_cli~ : Result[String, String]?,
  slimfit? : Result[Slimfit, String],
) -> Scan {
  let unchecked = []
  let newest = match newest_agent_cli {
    Some(Ok(commit)) => Some(commit)
    Some(Err(why)) => {
      unchecked.push(unread(AgentCli, why))
      None
    }
    None => None
  }
  let slimfit = match slimfit {
    Some(Ok(slimfit)) => Some(slimfit)
    Some(Err(why)) => {
      unchecked.push(unread(Slimfit, why))
      None
    }
    None => None
  }
  let findings = checked(files, newest_agent_cli=newest, slimfit?, unchecked~)
  { findings, unchecked, }
}

///|
/// `doctor`'s answer: each finding, the count of each rule's, and what it
/// could not check, each with why.
pub fn doctor(scan : Scan) -> Json {
  {
    "findings": Json::array(scan.findings.map(ToJson::to_json)),
    "counts": counts(scan.findings, prefix=""),
    "unchecked": Json::array(scan.unchecked.map(Json::string)),
  }
}

///|
/// How many findings each rule has, keyed `<prefix><rule>`.
fn counts(findings : Array[Finding], prefix~ : String) -> Json {
  let counts : Map[String, Json] = Map([])
  for group in grouped(findings) {
    counts["\{prefix}\{@help.Table::code(group.0)}"] = Json::number(
      group.1.length().to_double(),
    )
  }
  Json::object(counts)
}

///|
/// One task of `next`: the findings of one rule, a change that lands alone.
fn task(rule : Rule, findings : Array[Finding]) -> Json {
  let code = @help.Table::code(rule)
  let files = []
  for f in findings {
    for path in f.files {
      if !files.contains(path) {
        files.push(path)
      }
    }
  }
  let summary = if findings.length() == 1 {
    findings[0].finding
  } else {
    "\{findings.length()} files: \{@help.Table::help(rule)}"
  }
  let fixes = []
  for f in findings {
    if !fixes.contains(f.fix) {
      fixes.push(f.fix)
    }
  }
  {
    "kind": Json::string("drift-\{code}"),
    "summary": Json::string(summary),
    "files": Json::array(files.map(Json::string)),
    "evidence": Json::array(findings.map(f => Json::string(f.finding))),
    "steps": Json::string(
      "\{fixes.join("; ")}; then run `./gate.sh` and commit",
    ),
    "accept": Json::string(
      "`tide-cli doctor` answers no `\{code}` finding of these files (none whose `rule` is `\{code}` and whose `files` holds one of them), and its `unchecked` names no `\{code}` (none begins `\{code}: `): the rule was read on them and holds. Another rule's findings or `unchecked`, and doctor's exit, 0 whatever it finds, say nothing of this task",
    ),
  }
}

///|
/// `next`'s answer, and its exit: the findings as tasks, in the form
/// factorium's idle runs file, one per rule; `by` names what read them.
/// With `all` every task, else the first. Where the scan is incomplete, its
/// `next` says what was not checked and why, its keys as ever; with
/// `strict` it also names each in `unchecked`, is refused as a refusal is,
/// `error`, and exits `UNCHECKED`. Otherwise it exits 0.
pub fn next(
  scan : Scan,
  by~ : String,
  all~ : Bool,
  strict~ : Bool = false,
) -> (Json, Int32) {
  let tasks = grouped(scan.findings).map(group => task(group.0, group.1))
  let missed = scan.unchecked.join("; ")
  let next = match (tasks.is_empty(), scan.unchecked.is_empty()) {
    (true, true) => "nothing to do: `tide-cli doctor` finds no drift"
    (false, true) =>
      "do each task by its steps, then check its accept and commit"
    (true, false) =>
      "no task found, but the scan is incomplete, so drift may be missed: not checked: \{missed}; run `tide-cli next` again once it can read them"
    (false, false) =>
      "do each task by its steps, then check its accept and commit; the scan is incomplete, so more drift may be missed: not checked: \{missed}"
  }
  let answer : Map[String, Json] = {
    "by": Json::string(by),
    "counts": counts(scan.findings, prefix="drift-"),
    "next": Json::string(next),
  }
  if all {
    answer["tasks"] = Json::array(tasks)
  } else {
    answer["task"] = if tasks.is_empty() { Json::null() } else { tasks[0] }
  }
  if scan.unchecked.is_empty() || !strict {
    return (Json::object(answer), 0)
  }
  answer["unchecked"] = Json::array(scan.unchecked.map(Json::string))
  answer["error"] = Json::string(
    "the scan is incomplete: not checked: \{missed}",
  )
  (Json::object(answer), UNCHECKED)
}
