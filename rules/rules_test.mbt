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
/// The topics agent-cli's manual has and tide-cli keeps, each under its own
/// name or the name of its MoonBit form (`crates` is `packages`, `flux` is
/// `prove`); `release` does not apply yet.
test "the manual holds every topic tide-cli keeps, in agent-cli's order" {
  assert_eq(@rules.topics().map(topic => topic.0), [
    "beliefs", "packages", "prove", "output", "compose", "manual", "state", "handle",
    "capabilities", "database", "serve", "jobs", "streams", "sessions", "operators",
    "support", "alignment", "every-tool", "tests", "diagnose", "gate", "words", "checklist",
  ])
}

///|
async test "a topic read whole is agent-cli's at the pinned commit" {
  let rev = pinned()
  let write = @env.get_env_var("TIDE_CLI_RULES") == Some("write")
  let drifted = []
  for topic in @rules.topics() {
    guard topic.1 is AgentCli else { continue }
    let theirs = at_agent_cli(rev, topic.0)
    if write {
      @fs.write_text("rules/agent-cli/\{topic.0}.md", theirs)
    } else if theirs != topic.2 {
      drifted.push(topic.0)
    }
  }
  assert_eq(
    drifted,
    [],
    msg="rules/agent-cli/ differs from agent-cli at \{rev}; run `TIDE_CLI_RULES=write moon test --target native rules`",
  )
}

///|
test "a topic read whole from agent-cli names no Rust" {
  for topic in @rules.topics() {
    if topic.1 is AgentCli {
      assert_eq((topic.0, @rules.rust_named(topic.2)), (topic.0, []))
    }
  }
}

///|
test "tide-cli's own topics hold only their MoonBit form" {
  for topic in @rules.topics() {
    if topic.1 is TideCli {
      assert_eq((topic.0, @rules.rust_named(topic.2)), (topic.0, []))
    }
  }
  assert_eq(@rules.rust_named("Run cargo test on the crate."), [
    "cargo", "crate",
  ])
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
