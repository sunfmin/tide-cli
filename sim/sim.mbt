///|
/// The processes that open the store at once, the steps of its migrations
/// and the crashes a run may hold: the model's constants
/// (`models/Migrate.cfg`), so its traces are the model's behaviours.
const PROCESSES : Int32 = 3

///|
const STEPS : Int32 = 2

///|
const CRASHES : Int32 = 2

///|
/// The promise every step is checked for (`truefit.toml`, ADR 0014).
const MIGRATED_ONCE : String = "a-fresh-store-is-migrated-once"

///|
/// The one random source, seeded by the seed: splitmix64.
priv struct Random {
  mut state : UInt64
}

///|
/// The seed's random source: any letters and digits, hashed (FNV-1a).
fn Random::seeded(seed : String) -> Random {
  let mut hash = 14695981039346656037UL
  for char in seed {
    hash = (hash ^ char.to_int().to_uint64()) * 1099511628211UL
  }
  { state: hash, }
}

///|
/// A number in `0..<n`.
fn Random::below(self : Random, n : Int32) -> Int32 {
  self.state = self.state + 0x9E3779B97F4A7C15UL
  let mut z = self.state
  z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL
  z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL
  ((z ^ (z >> 31)) % n.to_uint64()).to_int()
}

///|
/// The stand-in of the store: what is committed, the advisory lock's
/// holder (0: none), and each process's open transaction; and where each
/// process is: the step it waits to take (`pc`, as the model names it).
/// Each line of a run holds it as the model's variables.
#derive(ToJson)
priv struct State {
  mut made : Bool
  mut version : Int32
  /// How many times each step of the migrations committed.
  applied : Array[Int32]
  mut holder : Int32
  pc : Array[String]
  /// Each process's transaction: whether it made the runtime's tables,
  /// the version it read (-1: none), the step it ran and the version it
  /// set (-1: none).
  txmade : Array[Bool]
  txat : Array[Int32]
  txran : Array[Int32]
  txset : Array[Int32]
  mut crashes : Int32
}

///|
fn State::new() -> State {
  {
    made: false,
    version: 0,
    applied: Array::make(STEPS, 0),
    holder: 0,
    pc: Array::make(PROCESSES, "current"),
    txmade: Array::make(PROCESSES, false),
    txat: Array::make(PROCESSES, -1),
    txran: Array::make(PROCESSES, -1),
    txset: Array::make(PROCESSES, -1),
    crashes: 0,
  }
}

///|
/// Ends process `p`'s transaction, its writes not committed, its lock
/// released.
fn State::rolled_back(self : State, p : Int32) -> Unit {
  if self.holder == p {
    self.holder = 0
  }
  self.txmade[p - 1] = false
  self.txat[p - 1] = -1
  self.txran[p - 1] = -1
  self.txset[p - 1] = -1
}

///|
/// The promise, of the state now: no step committed twice, and a process
/// whose opening returned left every step committed once.
fn State::migrated_once(self : State) -> Bool {
  self.applied.iter().all(n => n <= 1) &&
  (
    !self.pc.contains("done") ||
    (self.version == STEPS && self.applied.iter().all(n => n == 1))
  )
}

///|
/// Whether the promise is about this state: a step committed or an opening
/// returned.
fn State::migrating(self : State) -> Bool {
  self.applied.iter().any(n => n > 0) || self.pc.contains("done")
}

///|
suberror Crashed

///|
/// Process `p`'s connection to the stand-in: where the simulation lets it
/// take its next step (`false`: crash instead), and where it says the step
/// it waits at next.
priv struct Process {
  state : State
  p : Int32
  go : @aqueue.Queue[Bool]
  parked : @aqueue.Queue[(Int32, String)]
}

///|
/// Waits until the simulation lets the process take `step`; raises
/// `Crashed` when it crashes there instead.
async fn Process::take(self : Process, step : String) -> Unit {
  self.parked.put((self.p, step))
  if !self.go.get() {
    raise Crashed
  }
}

///|
impl @postgres.Migrating for Process with fn current(self) {
  self.take("current")
  if self.state.made {
    Some(self.state.version)
  } else {
    None
  }
}

///|
impl @postgres.Migrating for Process with fn transaction(self, body) {
  self.take("begin")
  let answer = body(self)
  self.take("commit")
  let state = self.state
  let i = self.p - 1
  state.made = state.made || state.txmade[i]
  if state.txran[i] >= 0 {
    state.applied[state.txran[i]] += 1
  }
  if state.txset[i] >= 0 {
    state.version = state.txset[i]
  }
  state.rolled_back(self.p)
  answer
}

///|
impl @postgres.Migrating for Process with fn lock(self) {
  self.take("lock")
  self.state.holder = self.p
}

///|
impl @postgres.Migrating for Process with fn prepare(self) {
  self.take("prepare")
  self.state.txmade[self.p - 1] = true
}

///|
impl @postgres.Migrating for Process with fn version(self) {
  self.take("version")
  // Under the lock the transaction reads what is committed: the version,
  // 0 in the tables it made itself.
  self.state.txat[self.p - 1] = self.state.version
  self.state.version
}

///|
impl @postgres.Migrating for Process with fn run(self, step) {
  self.take("run")
  self.state.txran[self.p - 1] = steps.search(step).unwrap()
}

///|
impl @postgres.Migrating for Process with fn set_version(self, version) {
  self.take("set")
  self.state.txset[self.p - 1] = version
}

///|
/// The migrations: each step's SQL, only told apart.
let steps : Array[String] = Array::makei(STEPS, n => "step \{n + 1}")

///|
/// Process `p` opening the store, until it returns or crashes.
async fn opening(process : Process) -> Unit {
  let answer = try {
    @postgres.migrate(process, steps) |> ignore
    "done"
  } catch {
    Crashed => "crashed"
    error => "raised \{error}"
  }
  process.parked.put((process.p, answer))
}

///|
/// One run of the seed `seed`: each line a step, the last the verdict.
async fn simulate(seed : String) -> Array[Json] {
  let random = Random::seeded(seed)
  let state = State::new()
  let go = Array::makei(PROCESSES, _ => @aqueue.Queue(kind=Unbounded))
  let parked = @aqueue.Queue(kind=Unbounded)
  let lines : Array[Json] = []
  @async.with_task_group(group => {
    let start = p => {
      group.spawn_bg(() => opening({ state, p, go: go[p - 1], parked, }))
    }
    for p in 1..<=PROCESSES {
      start(p)
      let (_, at) = parked.get()
      state.pc[p - 1] = at
    }
    for step = 1; ; step = step + 1 {
      // Each process that can move: one waiting for the lock another
      // holds cannot, nor one whose opening returned.
      let movable = Array::makei(PROCESSES, i => i + 1).filter(p => {
        let pc = state.pc[p - 1]
        pc != "done" && !(pc == "lock" && state.holder != 0)
      })
      if movable.is_empty() {
        if !state.pc.iter().all(pc => pc == "done") {
          lines.push({
            "verdict": "fail",
            "invariant": "every-opening-returns",
            "step": @json.to_json(step),
          })
        } else {
          lines.push({ "verdict": "pass" })
        }
        break
      }
      let p = movable[random.below(movable.length())]
      let pc = state.pc[p - 1]
      let event = if pc == "crashed" {
        start(p)
        "restart"
      } else if state.crashes < CRASHES && random.below(8) == 0 {
        state.crashes += 1
        state.rolled_back(p)
        go[p - 1].put(false)
        "crash"
      } else {
        go[p - 1].put(true)
        pc
      }
      let (_, at) = parked.get()
      state.pc[p - 1] = at
      let holds = state.migrated_once()
      lines.push({
        "step": @json.to_json(step),
        "event": "p\{p} \{event}",
        "state": @json.to_json(state),
        "checked": @json.to_json(
          if state.migrating() {
            [MIGRATED_ONCE]
          } else {
            []
          },
        ),
      })
      if !holds {
        lines.push({
          "verdict": "fail",
          "invariant": MIGRATED_ONCE,
          "step": @json.to_json(step),
        })
        break
      }
    }
    group.return_immediately()
  })
  lines
}

///|
/// `sim <seed>`: prints the run of the seed, one JSON line per step, the
/// last its verdict.
async fn main {
  let seed = @env.args().get(1).unwrap_or("0")
  for line in simulate(seed) {
    println(line.stringify())
  }
}
