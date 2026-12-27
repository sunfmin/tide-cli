///|
/// The skill, as committed; its one writer is this test, below.
let skill_path : String = "skills/tide-cli/SKILL.md"

///|
/// The commit of agent-cli whose topics the manual reads whole.
async fn pinned() -> String {
  @fs.read_text(".agent-cli-rev").trim().to_owned()
}

///|
/// A topic's language-independent rules at agent-cli's commit `rev`,
/// `help/common/<name>.md`, read from its public repository.
async fn at_agent_cli(rev : String, name : String) -> String {
  let url = "https://raw.githubusercontent.com/sunfmin/agent-cli/\{rev}/crates/agent-cli-rules/src/help/common/\{name}.md"
  let got = @process.run(
    "curl",
    ["-fsSL", "--retry", "2", url],
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  guard got.exit_code == 0 else {
    fail("curl \{url} exited \{got.exit_code}: \{got.stderr_text()}")
  }
  got.stdout_text()
}

///|
test "the manual is whole" {
  @help.check(@rules.manual())
}

///|
test "the manual explains how work lands and when to release" {
  let help = @rules.manual()
  let manual = help.manual()
  for
    word in [
      "factorium", "lightbox", "origin/proving", "promotion", "[idle]", "[cut]",
      "release.sh cut", "release.sh prepare", "release.sh wait",
    ] {
    assert_true(!manual.to_lower().contains(word), msg=word)
  }
  let hand_in = help.topic_help("hand-in")
  for
    word in [
      "ringmaster", "one directory", "one branch", "pushes the default branch", "GitHub issue",
    ] {
    assert_true(hand_in.contains(word), msg=word)
  }
  let release = help.topic_help("release")
  for
    word in [
      "owner asks", "sendoff plan NAME", "Review", "sendoff run <plan id>", "sunfmin/homebrew-tap",
    ] {
    assert_true(release.contains(word), msg=word)
  }
  assert_true(
    help
    .command_help("next")
    .contains(
      "tide-cli next --plan | ringmaster plan --crew 'fix drift' --plan-file -",
    ),
  )
}

///|
/// The topics agent-cli's manual has and tide-cli keeps, each under its own
/// name or the name of its MoonBit form (`crates` is `packages`, `flux` is
/// `prove`).
test "the manual holds every topic tide-cli keeps, in agent-cli's order" {
  assert_eq(@rules.topics().map(topic => topic.name), [
    "beliefs", "packages", "prove", "output", "compose", "manual", "state", "handle",
    "capabilities", "database", "serve", "jobs", "streams", "sessions", "operators",
    "support", "converge", "alignment", "every-tool", "tests", "diagnose", "gate",
    "hand-in", "release", "words", "checklist",
  ])
}

///|
async test "a common part is agent-cli's at the pinned commit" {
  let rev = pinned()
  let write = @env.get_env_var("TIDE_CLI_RULES") == Some("write")
  let drifted = []
  for topic in @rules.topics() {
    for part in topic.parts {
      guard part.0 is AgentCli else { continue }
      let name = topic.agent_cli_name()
      let theirs = at_agent_cli(rev, name)
      if write {
        @fs.write_text("rules/agent-cli/\{name}.md", theirs)
      } else if theirs != part.1 {
        drifted.push(topic.name)
      }
    }
  }
  assert_eq(
    drifted,
    [],
    msg="rules/agent-cli/ differs from agent-cli at \{rev}; run `TIDE_CLI_RULES=write moon test --target native rules`",
  )
}

///|
test "no topic names Rust" {
  for topic in @rules.topics() {
    assert_eq(
      (topic.name, @rules.rust_named(topic.markdown())),
      (topic.name, []),
    )
  }
  assert_eq(@rules.rust_named("Run cargo test on the crate."), [
    "cargo", "crate",
  ])
}

///|
test "a MoonBit part holds no line of its common part" {
  for topic in @rules.topics() {
    let common = topic.parts
      .filter(part => part.0 is AgentCli)
      .map(part => part.1.split("\n").map(line => line.to_owned()).collect())
      .flatten()
    for part in topic.parts {
      guard part.0 is TideCli else { continue }
      let copied = part.1
        .split("\n")
        .map(line => line.to_owned())
        .filter(line => line.trim() != "" && common.contains(line))
        .collect()
      assert_eq((topic.name, copied), (topic.name, []))
    }
  }
}

///|
test "capabilities leads one who asks for a command that sets something up to converge, which says when it does not fit" {
  let manual = @rules.manual()
  let capabilities = manual.topic_help("capabilities")
  guard capabilities
    .split("\n")
    .find_first(line => line.contains("sets something up"))
    is Some(line) else {
    fail(capabilities)
  }
  for word in ["installs", "a machine", "an account", "`converge`"] {
    assert_true(line.contains(word), msg=word)
  }
  let converge = manual.topic_help("converge")
  for
    fact in [
      "It does not fit", "cannot be read back", "cannot be repeated", "a fixed order is itself the business rule",
      "`tide-cli add converge`",
    ] {
    assert_true(converge.contains(fact), msg=fact)
  }
}

///|
test "a topic answers its common part, then its MoonBit form" {
  let database = @rules.topics().filter(topic => topic.name == "database")[0]
  let markdown = database.markdown()
  let changes = markdown.find("## Changes").unwrap()
  let moonbit = markdown.find("## In MoonBit").unwrap()
  assert_true(changes < moonbit)
  assert_true(markdown.contains("<name> changes [--since <cursor>]"))
  let tests = @rules.topics().filter(topic => topic.name == "tests")[0]
  assert_true(tests.markdown().contains("(help:prove)"))
  assert_true(!tests.markdown().contains("(help:flux)"))
}

///|
async test "the manual topic prints the help library's interface as moon info writes it" {
  let interface = @fs.read_text("help/pkg.generated.mbti")
  assert_true(
    @rules.manual().topic_help("manual").contains(interface.trim().to_owned()),
  )
}

///|
test "the manual topic shows the whole skill new writes" {
  let skill = @skeleton.files("<tool>").filter(file => {
      file.0 == "skills/<tool>/SKILL.md"
    })[0].1
  assert_true(
    @rules.manual()
    .topic_help("manual")
    .contains("```markdown\n\{skill.trim()}\n```"),
  )
}

///|
test "new's help names every seed it writes" {
  let help = @rules.manual().command_help("new")
  let seeds = @skeleton.files("plans")
    .filter(file => !file.1.contains(@skeleton.mark))
    .map(file => file.0.replace(old="plans", new="<name>"))
  let unnamed = seeds.filter(path => !help.contains(path))
  assert_eq(unnamed, [])
}

///|
test "the skill lists when to use tide-cli and keeps design guidance in the body" {
  let description = "Use when building or changing a command-line tool: every new one, and any repo with a tide-cli.toml (MoonBit)."
  let skill = @rules.skill()
  assert_true(skill.contains("\ndescription: \"\{description}\"\n---\n"))
  assert_true(@rules.manual().manual().contains("general design skill"))
  assert_true(@rules.manual().topic_help("release").contains("150 characters"))
}

///|
async test "the committed skill is the manual's" {
  let skill = @rules.skill()
  if @env.get_env_var("TIDE_CLI_SKILL") == Some("write") {
    @fs.write_text(skill_path, skill)
  }
  let committed = @fs.read_text(skill_path)
  assert_true(
    committed == skill,
    msg="\{skill_path} differs from `tide-cli help all`; run `TIDE_CLI_SKILL=write moon test --target native rules`",
  )
}

///|
test "words says how a tool registers its glossary and decisions, and ties a decision's promise to a test" {
  let words = @rules.manual().topic_help("words")
  for
    fact in [
      "\"GLOSSARY.md\" = \"glossary\"", "\"docs/adr/*.md\" = \"adr\"", "truefit promise --mark",
      "[[promise]]", "check = [\"test ", "## Considered Options",
    ] {
    assert_true(words.contains(fact), msg=fact)
  }
}

///|
test "the index and gate say whose a scratch directory is, and tests what kills a mutant in a copied package" {
  let manual = @rules.manual()
  assert_true(manual.index().contains("`tide-cli-new.…`"))
  for
    pair in [
      ("gate", "`tide-cli-new.…`"),
      ("gate", "`x-db.…`"),
      ("tests", "`help/request_test.mbt`"),
    ] {
    assert_true(manual.topic_help(pair.0).contains(pair.1), msg=pair.1)
  }
}

///|
test "gate says where a tool takes the scratch package's current files, never an older skeleton's" {
  let gate = @rules.manual().topic_help("gate")
  for
    fact in [
      "`scratch/scratch.mbt`, `scratch/scratch_test.mbt`, `scratch/scratch_wbtest.mbt` and `scripts/scratch-left.sh`",
      "tide-cli new <tool> --dir <scratch>", "from tide-cli's git history", "`$TMPDIR` in skeleton 29 alone",
    ] {
    assert_true(gate.contains(fact), msg=fact)
  }
}

///|
test "tests says what answers slimfit's uncovered on a copied package or main's dispatch" {
  let tests = @rules.manual().topic_help("tests")
  for
    fact in [
      "uncovered", "`help/parse.mbt`", "`cmd/main/main.mbt`", "runs in no test's own process",
      "manual().parse(", "slimfit keep", "Never copy tide-cli's `help/help_test.mbt`",
      "`help/help.mbt`, `help/markdown.mbt`, `help/request.mbt`, `help/words.mbt`",
      "the reason names no test of tide-cli's",
    ] {
    assert_true(tests.contains(fact), msg=fact)
  }
}

///|
test "help says which skeleton this tide-cli writes, and how to learn which one a tool is on" {
  let manual = @rules.manual()
  assert_true(
    manual
    .index()
    .contains("This tide-cli writes skeleton \{@skeleton.VERSION}: "),
  )
  let alignment = manual.topic_help("alignment")
  for
    fact in [
      "this tide-cli's is skeleton \{@skeleton.VERSION}",
      "`skeleton` in its `tide-cli.toml`",
      "git -C <repo> show origin/HEAD:tide-cli.toml",
      "tide-cli upgrade --dry-run --dir <repo>",
      "`tide-cli --version`",
    ] {
    assert_true(alignment.contains(fact), msg=fact)
  }
}

///|
test "release explains the sendoff check and the archive workflow on a pushed tag" {
  let release = @rules.manual().topic_help("release")
  for
    fact in [
      "sendoff.toml", "archs = \"arm64\"", "needs", "sendoff check", "annotated tag",
      "release vX.Y.Z", "release.sh build", "release.sh binary", "release.sh publish",
      "release.sh dry", "release.sh moon", "SHA256SUMS", "--verify-tag", "macOS 14 or later on arm64",
      "MACOSX_DEPLOYMENT_TARGET=14.0", "--target-dir", "vtool -show-build", "nm -u",
      "depends_on macos: :sonoma", "macos-15",
    ] {
    assert_true(release.contains(fact), msg=fact)
  }
}

///|
test "tide-cli add --help says what each capability brings and requires as the skeleton's catalogue holds it" {
  let page = @rules.manual().command_help("add")
  for constant in @skeleton.catalogue_constants() {
    if constant.0 == "BRINGS" || constant.0 == "REQUIRES" {
      assert_true(page.contains(constant.1))
    }
  }
}
