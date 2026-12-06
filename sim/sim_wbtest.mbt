///|
async test "every seed's processes migrate the fresh store once and each opening returns" {
  for seed in 0..<40 {
    let lines = simulate(seed.to_string())
    assert_eq(lines.last(), Some({ "verdict": "pass" }))
  }
}

///|
async test "a seed runs the same each time" {
  assert_eq(simulate("seven"), simulate("seven"))
}

///|
async test "the seeds reach a crash and a restart" {
  let events = []
  for seed in 0..<40 {
    for line in simulate(seed.to_string()) {
      if line is Object({ "event": String(event), .. }) {
        events.push(event)
      }
    }
  }
  assert_true(events.iter().any(event => event.has_suffix(" crash")))
  assert_true(events.iter().any(event => event.has_suffix(" restart")))
}
