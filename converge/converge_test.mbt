///|
/// The conditions of the target these tests bring to its state: each hand
/// that puts one right, one the target is well without, and one that comes
/// after two.
#derive(Eq, Debug)
enum Part {
  Base
  Notes
  Extra
  Owner
  Open
  Sent
}

///|
let parts : Array[Part] = [Base, Notes, Extra, Owner, Open, Sent]

///|
impl @help.Table for Part with fn code(self) {
  match self {
    Base => "base"
    Notes => "notes"
    Extra => "extra"
    Owner => "owner"
    Open => "open"
    Sent => "sent"
  }
}

///|
impl @help.Table for Part with fn help(self) {
  "It has its \{@help.Table::code(self)}."
}

///|
impl @converge.Condition for Part with fn after(self) {
  match self {
    Base => []
    Notes | Extra | Owner => [Base]
    Open => [Notes, Owner]
    Sent => [Open]
  }
}

///|
impl @converge.Condition for Part with fn rule(self) {
  let code = @help.Table::code(self)
  let (hand, does) = match self {
    Base | Notes | Extra => (@converge.Tool, "makes the \{code} of {target}")
    Owner => (Person, "sign {target}")
    Open => (Consent("others then read it"), "opens {target}")
    Sent => (Final("a letter sent is not unsent"), "sends {target}")
  }
  { hand, does, optional: self is Extra, }
}

///|
/// A target in memory: the parts that hold, and every action and look done
/// to it, in order.
priv struct Target {
  held : Array[Part]
  acts : Array[Part]
  mut looks : Int32
  mut pauses : Int32
}

///|
fn target(held : Array[Part]) -> Target {
  { held: held.copy(), acts: [], looks: 0, pauses: 0, }
}

///|
/// The parts that hold, in the order declared.
fn Target::holds(self : Target) -> Array[Part] {
  parts.filter(part => self.held.contains(part))
}

///|
fn Target::observe(self : Target, part : Part) -> @converge.Seen {
  self.looks += 1
  if self.held.contains(part) {
    Holds
  } else {
    Lacks("it has no \{@help.Table::code(part)}")
  }
}

///|
fn Target::put_right(self : Target, part : Part) -> Unit {
  self.acts.push(part)
  self.held.push(part)
}

///|
/// The target as `apply` reaches it, each way to it another where a test
/// gives one.
fn Target::world(
  self : Target,
  observe~ : async (Part) -> @converge.Seen = part => self.observe(part),
  put_right~ : async (Part) -> Unit = part => self.put_right(part),
  take_back~ : async (Part) -> Unit = part => {
    self.acts.push(part)
    self.held.retain(p => p != part)
  },
  pause~ : async () -> Unit = () => self.pauses += 1,
) -> @converge.World[Part] {
  @converge.World::new(observe~, put_right~, take_back~, pause~)
}

///|
let list : @converge.List[Part] = @converge.List::new(parts)

///|
let line : @converge.Line = { tool: "x", target: "t", }

///|
/// A run of every condition, with consent for all that take it.
let whole : @converge.Run = { only: [], consent: ["open", "sent"], wait: 0, }

///|
let bare : @converge.Run = { ..whole, consent: [], }

///|
/// Each set of parts that may hold as a run starts.
fn every_set() -> Array[Array[Part]] {
  Array::makei(1 << parts.length(), bits => {
    let held = []
    for i, part in parts {
      if ((bits >> i) & 1) == 1 {
        held.push(part)
      }
    }
    held
  })
}

///|
/// The field `key` of the condition `part` in `answer`, `null` when it has
/// none.
fn of(answer : Json, part : Part, key : String) -> Json raise {
  guard answer is Object(fields) &&
    fields.get("conditions") is Some(Array(conditions)) else {
    fail(answer.stringify())
  }
  for condition in conditions {
    guard condition is Object(condition) else { continue }
    if condition.get("condition") == Some(Json::string(@help.Table::code(part))) {
      return condition.get(key).unwrap_or(Json::null())
    }
  }
  fail("no \{@help.Table::code(part)}: \{answer.stringify()}")
}

///|
/// The field `key` of `answer`, `null` when it has none.
fn field(answer : Json, key : String) -> Json raise {
  guard answer is Object(fields) else { fail(answer.stringify()) }
  fields.get(key).unwrap_or(Json::null())
}

///|
/// The names one list of a plan holds, under `key`.
fn listed(answer : Json, key : String) -> Array[Json] raise {
  guard field(answer, key) is Array(steps) else { fail(answer.stringify()) }
  steps.map(step => field(step, "condition"))
}

///|
async test "apply from every set of conditions reaches the same end, and run again there does nothing" {
  for held in every_set() {
    let t = target(held)
    let (first, end) = list.apply(t.world(), line, whole)
    // Without its owner it goes as far as it can and says so.
    if held.contains(Owner) {
      assert_eq(end, Well)
    } else {
      assert_eq(end, NeedsPerson, msg=first.stringify())
      assert_true(!t.acts.contains(Owner))
      t.held.push(Owner)
      assert_eq(list.apply(t.world(), line, whole).1, Well)
    }
    assert_eq(t.holds(), parts)
    // Each missing one put right once, and no other.
    let missing = parts.filter(p => p != Owner && !held.contains(p))
    assert_eq(parts.filter(p => t.acts.contains(p)), missing)
    assert_eq(t.acts.length(), missing.length())
    let (again, end) = list.apply(t.world(), line, whole)
    assert_eq(end, Well)
    assert_eq(t.acts.length(), missing.length())
    assert_eq(field(again, "changed"), Json::boolean(false))
    assert_eq(field(again, "undo"), Json::null())
    // Well, it leaves nothing to run next.
    assert_eq(field(again, "then"), Json::null())
  }
}

///|
async test "an apply killed after any action is finished by the next, nothing done twice" {
  let all : Array[Part] = [Base, Notes, Extra, Open, Sent]
  for kill = 1; kill <= all.length(); kill = kill + 1 {
    let t = target([Owner])
    // The action done, its run never hears of it: ended there.
    let cut = t.world(put_right=part => {
      t.put_right(part)
      if t.acts.length() == kill {
        @async.sleep(60000)
      }
    })
    @async.with_task_group(group => {
      let run = group.spawn(
        () => list.apply(cut, line, whole),
        allow_failure=true,
        no_wait=true,
      )
      while t.acts.length() < kill {
        @async.pause()
      }
      // What a cancelled run does after is no killed run's: not counted.
      let (held, acts) = (t.held.copy(), t.acts.copy())
      run.cancel()
      let next = { held, acts, looks: 0, pauses: 0, }
      let (answer, end) = list.apply(next.world(), line, whole)
      assert_eq(end, Well)
      assert_eq(next.holds(), parts)
      assert_eq(next.acts.length(), all.length())
      for part in all {
        assert_true(next.acts.contains(part))
      }
      // Its answer names only what it did itself.
      guard field(answer, "done") is Array(did) else { fail("no done") }
      assert_eq(did.length(), all.length() - kill)
    })
  }
}

///|
async test "check and a plan act on nothing from any set, and the plan lists each condition that does not hold once" {
  for held in every_set() {
    let t = target(held)
    let checked = list.check(t.world(), line)
    let planned = list.plan(t.world(), line, bare)
    assert_eq((t.acts.length(), t.holds()), (0, held))
    let listed = [
      ..listed(planned, "plan"),
      ..listed(planned, "needs_consent"),
      ..listed(planned, "person"),
    ]
    let unmet = parts.filter(p => !(of(checked, p, "state") == "ok"))
    assert_eq(listed.length(), unmet.length())
    for part in unmet {
      assert_true(listed.contains(Json::string(@help.Table::code(part))))
    }
    let needed = parts.filter(p => p != Extra)
    assert_eq(
      field(checked, "well"),
      Json::boolean(needed.iter().all(p => held.contains(p))),
    )
    for part in parts {
      let state = of(checked, part, "state")
      // Never missing where what it comes after does not hold.
      if state == "missing" {
        assert_true(!held.contains(part))
        for before in part_after(part) {
          assert_eq(of(checked, before, "state"), "ok")
        }
      }
      assert_eq(state, of(planned, part, "state"))
    }
  }
}

///|
fn part_after(part : Part) -> FixedArray[Part] {
  @converge.Condition::after(part)
}

///|
async test "check tells a missing condition's reason and fix, and an unknown one what it waits for" {
  let answer = list.check(target([Base]).world(), line)
  assert_eq(answer, {
    "target": "t",
    "well": false,
    "conditions": [
      { "condition": "base", "state": "ok" },
      {
        "condition": "notes",
        "state": "missing",
        "why": "it has no notes",
        "fix": "run `x apply t`, which makes the notes of t",
      },
      {
        "condition": "extra",
        "state": "missing",
        "optional": true,
        "why": "it has no extra",
        "fix": "run `x apply t`, which makes the extra of t",
      },
      {
        "condition": "owner",
        "state": "missing",
        "why": "it has no owner",
        "fix": "sign t",
      },
      {
        "condition": "open",
        "state": "unknown",
        "waits_for": ["notes", "owner"],
      },
      { "condition": "sent", "state": "unknown", "waits_for": ["open"] },
    ],
  })
}

///|
async test "a plan says what it would do, what needs consent and why, what a person does, and the undo of what is missing now" {
  let t = target([Base, Owner])
  let answer = list.plan(t.world(), line, { ..whole, consent: ["sent"], })
  let does = (part : String, does : String) => {
    "condition": Json::string(part),
    "does": Json::string(does),
  }
  assert_eq(field(answer, "changed"), Json::boolean(true))
  assert_eq(field(answer, "plan"), [
    does("notes", "makes the notes of t"),
    does("extra", "makes the extra of t"),
    { "condition": "sent", "does": "sends t", "waits_for": ["open"] },
  ])
  assert_eq(field(answer, "needs_consent"), [
    {
      "condition": "open",
      "does": "opens t",
      "waits_for": ["notes"],
      "why": "others then read it",
      "consent": "--consent open",
    },
  ])
  assert_eq(field(answer, "person"), [])
  assert_eq(field(answer, "undo"), ["x revert t extra", "x revert t notes"])
  // Nothing it would do: no undo, and changed says so.
  let answer = list.plan(target(parts).world(), line, whole)
  assert_eq(field(answer, "changed"), Json::boolean(false))
  assert_eq(field(answer, "undo"), Json::null())
}

///|
async test "consent covers the condition it names and no other; a name that takes none, or is none, is refused before anything is done" {
  let t = target([Base, Notes, Extra, Owner])
  let (answer, end) = list.apply(t.world(), line, bare)
  assert_eq((end, t.acts.length()), (NeedsConsent, 0))
  assert_eq(
    of(answer, Open, "fix"),
    "run `x apply t --consent open`, which opens t: it needs consent, as others then read it",
  )
  assert_eq(field(answer, "then"), "x apply t")
  let (_, end) = list.apply(t.world(), line, { ..bare, consent: ["open"], })
  assert_eq((end, t.acts), (NeedsConsent, [Open]))
  let t = target([])
  for
    run in [
      { ..bare, consent: ["notes"], },
      { ..bare, consent: ["owner"], },
      { ..bare, consent: ["nosuch"], },
      { ..bare, only: ["nosuch"], },
    ] {
    let refused = try {
      list.apply(t.world(), line, run) |> ignore
      false
    } catch {
      Misnamed(_) => true
    }
    assert_true(refused)
  }
  assert_eq((t.acts.length(), t.looks), (0, 0))
}

///|
async test "a condition that cannot be put right keeps its reason and stops only those after it" {
  let t = target([Owner])
  let failing = t.world(put_right=part => {
    if part is Notes {
      t.acts.push(part)
      raise @converge.Cannot("the disk is full")
    }
    t.put_right(part)
  })
  let (answer, end) = list.apply(failing, line, whole)
  assert_eq(end, Unmet)
  // Tried once, and the rest gone on with.
  assert_eq(t.acts, [Base, Notes, Extra])
  assert_eq(
    of(answer, Notes, "why"),
    "it cannot be put right: the disk is full; still, it has no notes",
  )
  assert_eq(
    of(answer, Notes, "fix"),
    "clear what `why` says, then run `x apply t --consent open --consent sent`",
  )
  assert_eq(of(answer, Open, "waits_for"), ["notes"])
  assert_eq(field(answer, "done"), ["base", "extra"])
  assert_eq(field(answer, "undo"), ["x revert t extra", "x revert t base"])
  // One the target is well without does not keep it from being well.
  let t = target([Base, Notes, Owner, Open, Sent])
  let world = t.world(put_right=_ => raise @converge.Cannot("no"))
  let (answer, end) = list.apply(world, line, whole)
  assert_eq(end, Well)
  assert_eq(field(answer, "changed"), Json::boolean(false))
  // Said done and not so, it is told as missing, not as done.
  let world = target([Owner]).world(put_right=_ => ())
  let (answer, end) = list.apply(world, line, whole)
  assert_eq((end, field(answer, "done")), (Unmet, []))
  assert_eq(
    of(answer, Base, "why"),
    "it was put right, and does not hold; still, it has no base",
  )
}

///|
async test "an action whose answer was lost is read from the target as done" {
  let t = target([Owner])
  let deaf = t.world(put_right=part => {
    t.put_right(part)
    raise @converge.Cannot("the connection was lost")
  })
  let (answer, end) = list.apply(deaf, line, whole)
  assert_eq((end, t.holds()), (Well, parts))
  assert_eq(t.acts.length(), 5)
  assert_eq(field(answer, "done"), ["base", "notes", "extra", "open", "sent"])
}

///|
async test "a connection lost midway keeps what was found, tells the rest unknown, and the next run goes on" {
  let t = target([Base, Owner])
  let lost = Ref(false)
  let failing = t.world(
    observe=part => {
      if lost.val && !(part is Base) {
        raise @converge.Cannot("no route to it")
      }
      t.observe(part)
    },
    put_right=part => {
      t.put_right(part)
      lost.val = true
    },
  )
  let (answer, end) = list.apply(failing, line, bare)
  assert_eq(end, Unmet)
  assert_eq(of(answer, Base, "state"), "ok")
  assert_eq(of(answer, Owner, "state"), "unknown")
  assert_eq(of(answer, Owner, "was"), "ok")
  assert_eq(of(answer, Owner, "why"), "it cannot be read: no route to it")
  assert_eq(of(answer, Owner, "waits_for"), ["the target"])
  // It may have been done: its undo is safe either way.
  assert_eq(field(answer, "undo"), ["x revert t extra", "x revert t notes"])
  let done = t.acts.copy()
  lost.val = false
  let (_, end) = list.apply(t.world(), line, whole)
  assert_eq((end, t.holds()), (Well, parts))
  assert_eq(t.acts, [..done, Open, Sent])
}

///|
async test "waiting looks once a pause until the person has done it, then goes on; else it ends as before" {
  let t = target([Base, Notes, Extra])
  let run = { ..whole, wait: 5, }
  let signing = t.world(pause=() => {
    t.pauses += 1
    if t.pauses == 3 {
      t.held.push(Owner)
    }
  })
  let (_, end) = list.apply(signing, line, run)
  assert_eq((end, t.pauses, t.acts), (Well, 3, [Open, Sent]))
  let t = target([Base])
  let (answer, end) = list.apply(t.world(), line, run)
  assert_eq((end, t.pauses, t.acts), (NeedsPerson, 5, [Notes, Extra]))
  assert_eq(of(answer, Owner, "fix"), "sign t")
  assert_eq(
    field(answer, "then"),
    "x apply t --consent open --consent sent --wait 5",
  )
  // Nothing a person can do is waited for: only consent is missing.
  let t = target([Base, Notes, Extra, Owner])
  list.apply(t.world(), line, { ..bare, wait: 5, }) |> ignore
  assert_eq(t.pauses, 0)
}

///|
async test "only the conditions named are put right, and the end is of those" {
  let t = target([Base])
  let only = (names : FixedArray[String]) => { ..bare, only: names, }
  assert_eq(list.apply(t.world(), line, only(["notes"])).1, Well)
  assert_eq(t.acts, [Notes])
  // One that waits on another not named is not reached.
  assert_eq(list.apply(t.world(), line, only(["sent"])).1, Unmet)
  let (_, end) = list.apply(t.world(), line, only(["owner", "open"]))
  assert_eq((end, t.acts), (NeedsPerson, [Notes]))
}

///|
async test "an apply's undo, run line by line, leaves the target as it was; what is final is named and has no line" {
  let t = target([Owner, Extra])
  let (answer, _) = list.apply(t.world(), line, { ..bare, consent: ["open"], })
  guard field(answer, "undo") is Array(undo) else { fail("no undo") }
  assert_eq(undo, ["x revert t open", "x revert t notes", "x revert t base"])
  // What rests on another is taken back first.
  let (refused, end) = list.revert(t.world(), line, "base", dry_run=false)
  assert_eq(end, Unmet)
  assert_eq(
    field(refused, "why"),
    "what rests on it still holds: `notes`, `extra`, `owner`",
  )
  let t = target([Base, Notes, Owner, Open])
  for part in ["open", "notes"] {
    let acts = t.acts.length()
    let (dry, _) = list.revert(t.world(), line, part, dry_run=true)
    assert_eq(t.acts.length(), acts)
    let (answer, end) = list.revert(t.world(), line, part, dry_run=false)
    assert_eq((end, answer), (Well, dry))
    assert_eq(field(answer, "changed"), Json::boolean(true))
    // Again, it changes nothing.
    let (again, end) = list.revert(t.world(), line, part, dry_run=false)
    assert_eq((end, field(again, "changed")), (Well, Json::boolean(false)))
    assert_eq(field(again, "undo"), Json::null())
  }
  assert_eq(t.holds(), [Base, Owner])
  let t = target([Base, Notes, Owner, Open])
  let (answer, _) = list.revert(t.world(), line, "open", dry_run=false)
  assert_eq(field(answer, "undo"), ["x apply t --only open --consent open"])
  let (answer, _) = list.apply(t.world(), line, whole)
  assert_eq(field(answer, "undo"), ["x revert t open", "x revert t extra"])
  assert_eq(
    field(answer, "irreversible"),
    "`sent`: a letter sent is not unsent",
  )
  let t = target([Base, Notes, Extra, Owner, Open])
  let (answer, _) = list.apply(t.world(), line, whole)
  guard answer is Object(fields) else { fail("no answer") }
  assert_eq(fields.get("undo"), Some(Json::null()))
}

///|
async test "a revert that cannot be done says why, and one of a person's or a final condition is refused" {
  let t = target([Base])
  let edited = t.world(take_back=_ => raise @converge.Cannot("edited since"))
  let (answer, end) = list.revert(edited, line, "base", dry_run=false)
  assert_eq(end, Unmet)
  assert_eq(field(answer, "why"), "it cannot be taken back: edited since")
  let kept = t.world(take_back=_ => ())
  let (answer, end) = list.revert(kept, line, "base", dry_run=false)
  assert_eq(
    (end, field(answer, "why")),
    (Unmet, "it was taken back, and still holds"),
  )
  let unread = t.world(observe=_ => raise @converge.Cannot("no route to it"))
  let (answer, end) = list.revert(unread, line, "base", dry_run=false)
  assert_eq(
    (end, field(answer, "why")),
    (Unmet, "it cannot be read: no route to it"),
  )
  for name in ["owner", "sent", "nosuch"] {
    let refused = try {
      list.revert(t.world(), line, name, dry_run=false) |> ignore
      false
    } catch {
      Misnamed(_) => true
    }
    assert_true(refused, msg=name)
  }
}

///|
async test "a command line names the target as one word of a shell" {
  let line : @converge.Line = { tool: "x", target: "a b's", }
  let answer = list.check(target([]).world(), line)
  assert_eq(field(answer, "target"), "a b's")
  assert_eq(
    of(answer, Base, "fix"),
    "run `x apply 'a b'\\''s'`, which makes the base of 'a b'\\''s'",
  )
}

///|
test "a list says what is wrong with it: a name twice, one not declared before, one needed after an optional" {
  assert_eq(@converge.faults(parts), [])
  assert_eq(@converge.faults([Base, Base]), ["`base` is declared twice"])
  assert_eq(@converge.faults([Notes, Base]), [
    "`notes` comes after `base`, which is not declared before it",
  ])
  assert_eq(@converge.faults([Lone(false), Lone(true)]), [
    "`needed` is needed and comes after `aside`, which is optional",
  ])
}

///|
/// A condition the target is well without, and one it needs after it.
enum Lone {
  Lone(Bool)
}

///|
impl @help.Table for Lone with fn code(self) {
  if self is Lone(true) {
    "needed"
  } else {
    "aside"
  }
}

///|
impl @help.Table for Lone with fn help(_) {
  ""
}

///|
impl @converge.Condition for Lone with fn after(self) {
  if self is Lone(true) {
    [Lone(false)]
  } else {
    []
  }
}

///|
impl @converge.Condition for Lone with fn rule(self) {
  { hand: Tool, does: "", optional: self is Lone(false), }
}

///|
test "an end's name reads back" {
  for end in [@converge.Well, NeedsConsent, NeedsPerson, Unmet] {
    assert_eq(@converge.End::parse(end.code()), Some(end))
  }
  assert_eq(@converge.End::parse("ok"), None)
}
