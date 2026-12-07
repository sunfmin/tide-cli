///|
test "only a common part's links are led to tide-cli's names" {
  let topic = {
    name: "tests",
    parts: [
      (AgentCli, "See [it](help:flux).\n"),
      (TideCli, "See [it](help:flux).\n"),
    ],
  }
  assert_eq(topic.markdown(), "See [it](help:prove).\n\nSee [it](help:flux).\n")
}
