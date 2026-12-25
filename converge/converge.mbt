///|
/// Who puts a condition right. What cannot be undone, spends money or is
/// seen outside is `Consent` or `Final`, so the loop alone never does it.
pub(all) enum Hand {
  /// The tool, by itself: safe to repeat, and `revert` takes it back.
  Tool
  /// The tool, once consent names it: why it needs consent.
  Consent(String)
  /// The tool, once consent names it, and nothing takes it back: why.
  Final(String)
  /// Only a person.
  Person
}

///|
/// How a condition is put right: by whom; what that does, as a sentence
/// says it after "which" ("makes the directory {target}"), for a person's
/// the exact thing to do, `{target}` standing for the target; and whether
/// the target is well without it.
pub(all) struct Rule {
  hand : Hand
  does : String
  optional : Bool
}

///|
/// A tool's conditions: an enum of its core, one variant each, whose
/// `code` is the condition's name and whose `help` says what holds.
pub(open) trait Condition: @help.Table {
  /// The conditions that must hold before this one can be known, each
  /// declared before it.
  fn after(Self) -> FixedArray[Self]
  fn rule(Self) -> Rule
}

///|
/// What reading a condition from the target finds: it holds, or it does
/// not, and why. One that cannot be read raises instead.
pub(all) enum Seen {
  Holds
  Lacks(String)
}

///|
/// Why a condition cannot be read, put right or taken back, in words for
/// the answer; any other error is shown as it is.
pub(all) suberror Cannot {
  Cannot(String)
}

///|
/// The target, as the tool's effect package reaches it: a tuple, as `moon
/// prove` reads no struct with an `async` function in a field.
pub struct World[C](
  (async (C) -> Seen, async (C) -> Unit, async (C) -> Unit, async () -> Unit),
)

///|
/// The target reached by four functions. `observe` reads a condition,
/// changing nothing, and is called only while all it comes after hold.
/// `put_right` puts right one just read as missing: safe to repeat, since a
/// run may be killed before it returns. `take_back` takes back what
/// `put_right` did, and raises where the target holds something else by
/// now. `pause` waits a second before the target is looked at again.
pub fn[C] World::new(
  observe~ : async (C) -> Seen,
  put_right~ : async (C) -> Unit,
  take_back~ : async (C) -> Unit,
  pause~ : async () -> Unit,
) -> World[C] {
  World((observe, put_right, take_back, pause))
}

///|
/// The tool's name and the target, as each command line of an answer
/// names them.
pub(all) struct Line {
  tool : String
  target : String
}

///|
/// What an `apply` was asked: the only conditions it puts right, every one
/// when empty; those consent is given for; and how many seconds it keeps
/// looking for what only a person can do.
pub(all) struct Run {
  only : FixedArray[String]
  consent : FixedArray[String]
  wait : Int32
}

///|
/// How an `apply` or a `revert` ended, by which its exit code is chosen.
#derive(Eq, Debug)
pub(all) enum End {
  /// Every condition the run was asked for holds, the optional aside.
  Well
  /// What is left needs consent, or consent and a person.
  NeedsConsent
  /// What is left only a person can do.
  NeedsPerson
  /// Something could not be read, put right or taken back.
  Unmet
}

///|
/// The end's name, under `end` in an answer.
pub fn End::code(self : End) -> String {
  match self {
    Well => "well"
    NeedsConsent => "needs_consent"
    NeedsPerson => "needs_person"
    Unmet => "unmet"
  }
}

///|
/// The end whose name is `code`, if one is.
pub fn End::parse(code : String) -> End? {
  [End::Well, NeedsConsent, NeedsPerson, Unmet]
  .iter()
  .find_first(end => end.code() == code)
}

///|
/// The name of `condition`.
fn[C : Condition] code(condition : C) -> String {
  @help.Table::code(condition)
}

///|
/// A name in the arguments the list cannot take: why.
pub(all) suberror Misnamed {
  Misnamed(String)
}

///|
/// What is known of a condition: it holds, it does not, or neither, which
/// is never told as missing.
#derive(Eq)
priv enum State {
  Met
  Missing
  Unknown
}

///|
fn State::met(
  self : State,
) -> Bool where {
  proof_ensure: result => {
    result ==
    (match self {
      Met => true
      _ => false
    })
  },
} {
  match self {
    Met => true
    Missing | Unknown => false
  }
}

///|
/// Whether the loop may put a condition right: one not tried in this run
/// yet, asked for, and the tool's, with consent where it needs it.
fn may(
  hand : Hand,
  consented~ : Bool,
  asked~ : Bool,
  tried~ : Bool,
) -> Bool where {
  proof_ensure: result => {
    !result ||
    (
      asked &&
      !tried &&
      (match hand {
        Tool => true
        Consent(_) | Final(_) => consented
        Person => false
      })
    )
  },
} {
  if asked && !tried {
    match hand {
      Tool => true
      Consent(_) | Final(_) => consented
      Person => false
    }
  } else {
    false
  }
}

///|
/// Whether every condition that `i` comes after holds: `waits[j]` comes
/// after `on[j]`.
fn ready(
  states : FixedArray[State],
  waits : FixedArray[Int32],
  on : FixedArray[Int32],
  i : Int32,
) -> Bool where {
  proof_require: waits.length() == on.length(),
  proof_require: ∀ j : Int32,
    0 <= j && j < on.length() → 0 <= on[j] && on[j] < states.length(),
  proof_ensure: result => {
    !result ||
    (∀ j : Int32,
      0 <= j && j < on.length() && waits[j] == i →
      (match states[on[j]] {
        Met => true
        _ => false
      }))
  },
} {
  for k = 0; k < on.length(); k = k + 1 {
    if waits[k] == i {
      if !states[on[k]].met() {
        break false
      }
    }
  } nobreak {
    true
  } where {
    proof_invariant: 0 <= k && k <= on.length(),
    proof_invariant: ∀ j : Int32,
      0 <= j && j < k && waits[j] == i →
      (match states[on[j]] {
        Met => true
        _ => false
      }),
  }
}

///|
/// The condition to put right next, or -1 when there is none. The one
/// place that chooses, proved: only one read as missing, which the run may
/// put right, and only once all it comes after hold; so never one that
/// holds or is unknown, and none before what it depends on.
fn next(
  states : FixedArray[State],
  free : FixedArray[Bool],
  waits : FixedArray[Int32],
  on : FixedArray[Int32],
) -> Int32 where {
  proof_require: free.length() == states.length(),
  proof_require: waits.length() == on.length(),
  proof_require: ∀ j : Int32,
    0 <= j && j < on.length() → 0 <= on[j] && on[j] < states.length(),
  proof_ensure: result => {
    result == -1 ||
    (
      0 <= result &&
      result < states.length() &&
      free[result] &&
      (match states[result] {
        Missing => true
        _ => false
      }) &&
      (∀ j : Int32,
        0 <= j && j < on.length() && waits[j] == result →
        (match states[on[j]] {
          Met => true
          _ => false
        }))
    )
  },
} {
  for i = 0, found = -1; i < states.length(); {
    if found < 0 {
      match states[i] {
        Missing =>
          if free[i] {
            if ready(states, waits, on, i) {
              continue i + 1, i
            } else {
              continue i + 1, found
            }
          } else {
            continue i + 1, found
          }
        Met | Unknown => continue i + 1, found
      }
    } else {
      continue i + 1, found
    }
  } nobreak {
    found
  } where {
    proof_invariant: 0 <= i && i <= states.length(),
    proof_invariant: found == -1 ||
    (
      0 <= found &&
      found < states.length() &&
      free[found] &&
      (match states[found] {
        Missing => true
        _ => false
      }) &&
      (∀ j : Int32,
        0 <= j && j < on.length() && waits[j] == found →
        (match states[on[j]] {
          Met => true
          _ => false
        }))
    ),
  }
}

///|
/// A tool's conditions in the order declared, and which comes after which:
/// the condition at `waits[j]` after the one at `on[j]`.
struct List[C] {
  conditions : FixedArray[C]
  waits : FixedArray[Int32]
  on : FixedArray[Int32]
}

///|
/// What is wrong with a list of conditions: a name twice, one that comes
/// after a condition not declared before it (so none waits on itself), and
/// one the target needs that comes after one it does not.
pub fn[C : Condition] faults(conditions : Array[C]) -> Array[String] {
  let faults = []
  for i, c in conditions {
    let before = conditions[:i]
    if before.iter().any(b => code(b) == code(c)) {
      faults.push("`\{code(c)}` is declared twice")
    }
    for a in c.after() {
      if !before.iter().any(b => code(b) == code(a)) {
        faults.push(
          "`\{code(c)}` comes after `\{code(a)}`, which is not declared before it",
        )
      }
      if a.rule().optional && !c.rule().optional {
        faults.push(
          "`\{code(c)}` is needed and comes after `\{code(a)}`, which is optional",
        )
      }
    }
  }
  faults
}

///|
/// The list of `conditions`, every one the tool has. A list with
/// [`faults`] ends the program: the tool's gate meets it first.
pub fn[C : Condition] List::new(conditions : Array[C]) -> List[C] {
  let faults = faults(conditions)
  guard faults.is_empty() else { abort(faults.join("; ")) }
  let (waits, on) = ([], [])
  for i, c in conditions {
    for a in c.after() {
      if conditions.search_by(b => code(b) == code(a)) is Some(at) {
        waits.push(i)
        on.push(at)
      }
    }
  }
  {
    conditions: FixedArray::from_array(conditions),
    waits: FixedArray::from_array(waits),
    on: FixedArray::from_array(on),
  }
}

///|
/// What one look at the target found, each condition by its place in the
/// list: its state, and why it is missing or cannot be read.
priv struct Look {
  states : FixedArray[State]
  whys : FixedArray[String]
}

///|
/// Reads each condition from the target. One that comes after a condition
/// that does not hold is not read: it is unknown. One that cannot be read
/// is unknown too, and those that do not come after it are read all the
/// same.
async fn[C] List::look(self : List[C], world : World[C]) -> Look noraise {
  let n = self.conditions.length()
  let states = FixedArray::make(n, Unknown)
  let whys = FixedArray::make(n, "")
  for i, c in self.conditions {
    guard ready(states, self.waits, self.on, i) else { continue }
    try (world.0.0)(c) catch {
      error => whys[i] = "it cannot be read: \{said(error)}"
    } noraise {
      Holds => states[i] = Met
      Lacks(why) => {
        states[i] = Missing
        whys[i] = why
      }
    }
  }
  { states, whys, }
}

///|
/// What `error` says.
fn said(error : Error) -> String {
  match error {
    Cannot(why) => why
    error => error.to_string()
  }
}

///|
/// The names of the conditions that `i` comes after and that do not hold.
fn[C : Condition] List::unmet(
  self : List[C],
  look : Look,
  i : Int32,
) -> Array[String] {
  let names = []
  for j, waiting in self.waits {
    if waiting == i && look.states[self.on[j]] != Met {
      names.push(code(self.conditions[self.on[j]]))
    }
  }
  names
}

///|
/// What an unknown condition waits for: those before it that do not hold,
/// else the target itself, which could not be read.
fn[C : Condition] List::waits_for(
  self : List[C],
  look : Look,
  i : Int32,
) -> Json {
  let unmet = self.unmet(look, i)
  ToJson::to_json(if unmet.is_empty() { ["the target"] } else { unmet })
}

///|
/// The place of the condition `name` in the list.
fn[C : Condition] List::place(
  self : List[C],
  name : String,
) -> Int32 raise Misnamed {
  for i, c in self.conditions {
    if code(c) == name {
      return i
    }
  }
  raise Misnamed(
    "no condition `\{name}`; they are \{self.conditions.iter().map(c => code(c)).join(", ")}",
  )
}

///|
/// Refuses a run naming a condition there is not, or giving consent for one
/// that takes none: consent covers what the plan listed as needing it, and
/// nothing else.
fn[C : Condition] List::named(self : List[C], run : Run) -> Unit raise Misnamed {
  for name in run.only {
    self.place(name) |> ignore
  }
  for name in run.consent {
    if self.conditions[self.place(name)].rule().hand is (Tool | Person) {
      raise Misnamed("`\{name}` takes no consent")
    }
  }
}

///|
/// Whether `run` was asked for `condition`.
fn[C : Condition] Run::asks(self : Run, condition : C) -> Bool {
  self.only.is_empty() || self.only.contains(code(condition))
}

///|
/// `word` as one word of a shell's command line: quoted unless it is plain.
fn quoted(word : String) -> String {
  let plain = word
    .iter()
    .all(c => {
      c
      is ('a'..<='z'
      | 'A'..<='Z'
      | '0'..<='9'
      | '_'
      | '-'
      | '.'
      | '/'
      | ':'
      | '@')
    })
  if plain && word != "" {
    word
  } else {
    "'" + word.replace_all(old="'", new="'\\''") + "'"
  }
}

///|
/// The command line `<tool> <verb> <target> <rest>`.
fn Line::command(self : Line, verb : String, rest : Array[String]) -> String {
  [self.tool, verb, quoted(self.target), ..rest].join(" ")
}

///|
/// The command line of `run` again, consent for `also` added to it.
fn Line::again(self : Line, run : Run, also? : String) -> String {
  let rest = []
  for name in run.only {
    rest.push("--only \{name}")
  }
  for name in run.consent {
    rest.push("--consent \{name}")
  }
  if also is Some(name) && !run.consent.contains(name) {
    rest.push("--consent \{name}")
  }
  if run.wait > 0 {
    rest.push("--wait \{run.wait}")
  }
  self.command("apply", rest)
}

///|
/// What putting `condition` right does, the target named.
fn[C : Condition] Line::does(self : Line, condition : C) -> String {
  condition.rule().does.replace_all(old="{target}", new=quoted(self.target))
}

///|
/// The conditions as `look` found them, each with what to do about it by
/// running `run` again; `problems`, why this run could not put one right,
/// and `seen`, those an earlier look of this run found to hold.
fn[C : Condition] List::found(
  self : List[C],
  look : Look,
  line : Line,
  run : Run,
  problems~ : FixedArray[String?] = FixedArray::make(
    self.conditions.length(),
    None,
  ),
  held~ : FixedArray[Bool] = FixedArray::make(self.conditions.length(), false),
) -> Json {
  let found = []
  for i, c in self.conditions {
    let rule = c.rule()
    let fields : Map[String, Json] = {
      "condition": Json::string(code(c)),
      "state": Json::string(
        match look.states[i] {
          Met => "ok"
          Missing => "missing"
          Unknown => "unknown"
        },
      ),
    }
    if rule.optional {
      fields["optional"] = Json::boolean(true)
    }
    match look.states[i] {
      Met => ()
      Missing => {
        let why = match problems[i] {
          Some(problem) => "\{problem}; still, \{look.whys[i]}"
          None => look.whys[i]
        }
        fields["why"] = Json::string(why)
        let fix = match (problems[i], rule.hand) {
          (_, Person) => line.does(c)
          (Some(_), _) => "clear what `why` says, then run `\{line.again(run)}`"
          (_, Tool) => "run `\{line.again(run)}`, which \{line.does(c)}"
          (_, Consent(why) | Final(why)) =>
            "run `\{line.again(run, also=code(c))}`, which \{line.does(c)}: it needs consent, as \{why}"
        }
        fields["fix"] = Json::string(fix)
      }
      Unknown => {
        let why = match problems[i] {
          Some(problem) if look.whys[i] != "" => "\{look.whys[i]}; \{problem}"
          _ => look.whys[i]
        }
        if why != "" {
          fields["why"] = Json::string(why)
        }
        if held[i] {
          fields["was"] = "ok"
        }
        fields["waits_for"] = self.waits_for(look, i)
      }
    }
    found.push(Json::object(fields))
  }
  Json::array(found)
}

///|
/// How a run stands at `look`: what stops each condition it was asked for,
/// the optional aside, the most pressing first: one that could not be read
/// or put right, then consent, then a person.
fn[C : Condition] List::end(
  self : List[C],
  look : Look,
  run : Run,
  tried~ : FixedArray[Bool],
) -> End {
  let mut end = Well
  for i, c in self.conditions {
    let rule = c.rule()
    guard !rule.optional && run.asks(c) && look.states[i] != Met else {
      continue
    }
    let stops = match (look.states[i], rule.hand) {
      (Unknown, _) => {
        // One asked for that waits on others asked for ends as they do.
        let unmet = self.unmet(look, i)
        if !unmet.is_empty() &&
          (run.only.is_empty() || unmet.iter().all(n => run.only.contains(n))) {
          continue
        }
        Unmet
      }
      (_, Person) => NeedsPerson
      (_, Consent(_) | Final(_)) if !tried[i] => NeedsConsent
      _ => Unmet
    }
    end = match (end, stops) {
      (Unmet, _) | (_, Unmet) => Unmet
      (NeedsConsent, _) | (_, NeedsConsent) => NeedsConsent
      _ => stops
    }
  }
  end
}

///|
/// Writes into `answer` what takes back the conditions `changed`, given in
/// the order they were put right: `undo`, the last one's line first, `null`
/// when none can be, and `irreversible`, why each that cannot be cannot.
fn[C : Condition] List::undoing(
  self : List[C],
  changed : Array[Int32],
  line : Line,
  answer : Map[String, Json],
) -> Unit {
  guard !changed.is_empty() else { return }
  let (undo, never) = ([], [])
  for i in changed.rev() {
    let c = self.conditions[i]
    if c.rule().hand is Final(why) {
      never.push("`\{code(c)}`: \{why}")
    } else {
      undo.push(Json::string(line.command("revert", [code(c)])))
    }
  }
  answer["undo"] = if undo.is_empty() {
    Json::null()
  } else {
    Json::array(undo)
  }
  if !never.is_empty() {
    answer["irreversible"] = Json::string(never.join("; "))
  }
}

///|
/// Answers every condition as the target has it, changing nothing.
pub async fn[C : Condition] List::check(
  self : List[C],
  world : World[C],
  line : Line,
) -> Json noraise {
  let look = self.look(world)
  let run = { only: [], consent: [], wait: 0, }
  let end = self.end(
    look,
    run,
    tried=FixedArray::make(self.conditions.length(), false),
  )
  {
    "target": Json::string(line.target),
    "well": Json::boolean(end is Well),
    "conditions": self.found(look, line, run),
  }
}

///|
/// Answers what `apply` would do, changing nothing: under `plan` what it
/// would put right, under `needs_consent` and `person` what it would leave
/// for either; each that is unknown yet with what it waits for, done only
/// if it is then missing. `changed` and `undo` are of what is missing now.
pub async fn[C : Condition] List::plan(
  self : List[C],
  world : World[C],
  line : Line,
  run : Run,
) -> Json raise Misnamed {
  self.named(run)
  let look = self.look(world)
  let (plan, consent, person, changed) = ([], [], [], [])
  for i, c in self.conditions {
    guard run.asks(c) && look.states[i] != Met else { continue }
    let step : Map[String, Json] = {
      "condition": Json::string(code(c)),
      "does": Json::string(line.does(c)),
    }
    if look.states[i] == Unknown {
      step["waits_for"] = self.waits_for(look, i)
    }
    match c.rule().hand {
      Person => person.push(Json::object(step))
      Consent(why) | Final(why) if !run.consent.contains(code(c)) => {
        step["why"] = Json::string(why)
        step["consent"] = Json::string("--consent \{code(c)}")
        consent.push(Json::object(step))
      }
      _ => {
        plan.push(Json::object(step))
        if look.states[i] == Missing {
          changed.push(i)
        }
      }
    }
  }
  let answer : Map[String, Json] = {
    "target": Json::string(line.target),
    "changed": Json::boolean(!changed.is_empty()),
    "plan": Json::array(plan),
    "needs_consent": Json::array(consent),
    "person": Json::array(person),
    "conditions": self.found(look, line, run),
  }
  self.undoing(changed, line, answer)
  Json::object(answer)
}

///|
/// Brings the target to where every condition `run` asks for holds, as far
/// as the tool can: looks at it, puts right what is missing and may be, each
/// condition once, and looks again, until a look leaves nothing to do; then,
/// while a person's is missing, for `run.wait` more looks. One that cannot
/// be put right stops only those that come after it. Every state it answers
/// is read from the target by the last look, whoever put it right.
pub async fn[C : Condition] List::apply(
  self : List[C],
  world : World[C],
  line : Line,
  run : Run,
) -> (Json, End) raise Misnamed {
  self.named(run)
  let n = self.conditions.length()
  let tried = FixedArray::make(n, false)
  let held = FixedArray::make(n, false)
  let problems : FixedArray[String?] = FixedArray::make(n, None)
  let acted : Array[Int32] = []
  let mut look = self.look(world)
  let mut looks = run.wait
  for ;; {
    for i, state in look.states {
      held[i] = held[i] || state == Met
    }
    let before = acted.length()
    for ;; {
      let free = FixedArray::makei(n, i => {
        let c = self.conditions[i]
        may(
          c.rule().hand,
          consented=run.consent.contains(code(c)),
          asked=run.asks(c),
          tried=tried[i],
        )
      })
      let i = next(look.states, free, self.waits, self.on)
      if i < 0 {
        break
      }
      tried[i] = true
      acted.push(i)
      problems[i] = Some("it was put right, and does not hold")
      (world.0.1)(self.conditions[i]) catch {
        error => problems[i] = Some("it cannot be put right: \{said(error)}")
      }
    }
    if acted.length() == before {
      guard looks > 0 && self.end_waits(look, run) else { break }
      looks -= 1
      (world.0.3)() catch {
        _ => break
      }
    }
    look = self.look(world)
  }
  let end = self.end(look, run, tried~)
  // Missing still, it was not changed; unreadable now, it may have been.
  let changed = acted.filter(i => look.states[i] != Missing)
  let answer : Map[String, Json] = {
    "target": Json::string(line.target),
    "end": Json::string(end.code()),
    "changed": Json::boolean(!changed.is_empty()),
    "done": ToJson::to_json(changed.map(i => code(self.conditions[i]))),
    "conditions": self.found(look, line, run, problems~, held~),
  }
  if end != Well {
    answer["then"] = Json::string(line.again(run))
  }
  self.undoing(changed, line, answer)
  (Json::object(answer), end)
}

///|
/// Whether a person's condition that `run` needs is missing at `look`.
fn[C : Condition] List::end_waits(
  self : List[C],
  look : Look,
  run : Run,
) -> Bool {
  for i, c in self.conditions {
    if look.states[i] == Missing &&
      run.asks(c) &&
      c.rule() is { hand: Person, optional: false, .. } {
      return true
    }
  }
  false
}

///|
/// Takes back the condition `name`, what an `apply`'s `undo` runs: nothing
/// where it does not hold. Refused, `Unmet`, while one that comes after it
/// holds, since that rests on it.
pub async fn[C : Condition] List::revert(
  self : List[C],
  world : World[C],
  line : Line,
  name : String,
  dry_run~ : Bool,
) -> (Json, End) raise Misnamed {
  let at = self.place(name)
  let c = self.conditions[at]
  match c.rule().hand {
    Person =>
      raise Misnamed("`\{name}` is a person's to put right and take back")
    Final(why) => raise Misnamed("`\{name}` cannot be taken back: \{why}")
    Tool | Consent(_) => ()
  }
  let answer : Map[String, Json] = {
    "target": Json::string(line.target),
    "condition": Json::string(name),
  }
  let stopped = (why : String, fix : String) => {
    answer["end"] = Json::string(Unmet.code())
    answer["changed"] = Json::boolean(false)
    answer["why"] = Json::string(why)
    answer["fix"] = Json::string(fix)
    (Json::object(answer), Unmet)
  }
  let again = "run `\{line.command("revert", [name])}` again"
  let look = self.look(world)
  if look.states[at] == Unknown && self.unmet(look, at).is_empty() {
    return stopped(look.whys[at], "make the target readable, then \{again}")
  }
  let changed = look.states[at] == Met
  if changed {
    let resting = []
    for j, waited in self.on {
      if waited == at && look.states[self.waits[j]] == Met {
        resting.push("`\{code(self.conditions[self.waits[j]])}`")
      }
    }
    if !resting.is_empty() {
      let resting = resting.join(", ")
      return stopped(
        "what rests on it still holds: \{resting}",
        "take back \{resting} first, then \{again}",
      )
    }
    if !dry_run {
      (world.0.2)(c) catch {
        error =>
          return stopped(
            "it cannot be taken back: \{said(error)}",
            "clear what `why` says, then \{again}",
          )
      }
      if self.look(world).states[at] == Met {
        return stopped(
          "it was taken back, and still holds",
          "find what puts it right again, then \{again}",
        )
      }
    }
  }
  answer["end"] = Json::string(Well.code())
  answer["changed"] = Json::boolean(changed)
  if changed {
    let consent = if c.rule().hand is Consent(_) {
      ["--consent \{name}"]
    } else {
      []
    }
    answer["undo"] = Json::array([
      Json::string(line.command("apply", ["--only \{name}", ..consent])),
    ])
  }
  (Json::object(answer), Well)
}
