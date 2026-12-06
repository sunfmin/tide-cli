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
priv struct World {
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
  /// Where the simulation lets each process take its next step (`false`:
  /// crash instead), and where each says the step it waits at next.
  go : Array[@aqueue.Queue[Bool]]
  parked : @aqueue.Queue[(Int32, String)]
}

///|
fn World::new() -> World {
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
    go: Array::makei(PROCESSES, _ => @aqueue.Queue(kind=Unbounded)),
    parked: @aqueue.Queue(kind=Unbounded),
  }
}

///|
/// Ends process `p`'s transaction, its writes not committed, its lock
/// released.
fn World::rolled_back(self : World, p : Int32) -> Unit {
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
fn World::migrated_once(self : World) -> Bool {
  self.applied.iter().all(n => n <= 1) &&
  self.pc
  .iter()
  .all(pc => {
    pc != "done" ||
    (self.version == STEPS && self.applied.iter().all(n => n == 1))
  })
}

///|
/// Whether the promise is about this state: a step committed or an opening
/// returned.
fn World::migrating(self : World) -> Bool {
  self.applied.iter().any(n => n > 0) || self.pc.contains("done")
}

///|
fn World::state(self : World) -> Json {
  {
    "made": @json.to_json(self.made),
    "version": @json.to_json(self.version),
    "applied": @json.to_json(self.applied),
    "holder": @json.to_json(self.holder),
    "pc": @json.to_json(self.pc),
    "txmade": @json.to_json(self.txmade),
    "txat": @json.to_json(self.txat),
    "txran": @json.to_json(self.txran),
    "txset": @json.to_json(self.txset),
    "crashes": @json.to_json(self.crashes),
  }
}

///|
suberror Crashed

///|
/// Process `p`'s connection to the stand-in.
priv struct Process {
  world : World
  p : Int32
}

///|
/// Waits until the simulation lets the process take `step`; raises
/// `Crashed` when it crashes there instead.
async fn Process::take(self : Process, step : String) -> Unit {
  self.world.parked.put((self.p, step))
  if !self.world.go[self.p - 1].get() {
    raise Crashed
  }
}

///|
impl @postgres.Migrating for Process with fn current(self) {
  self.take("current")
  if self.world.made {
    Some(self.world.version)
  } else {
    None
  }
}

///|
impl @postgres.Migrating for Process with fn transaction(self, body) {
  self.take("begin")
  let answer = body(self)
  self.take("commit")
  let world = self.world
  let i = self.p - 1
  world.made = world.made || world.txmade[i]
  if world.txran[i] >= 0 {
    world.applied[world.txran[i]] += 1
  }
  if world.txset[i] >= 0 {
    world.version = world.txset[i]
  }
  world.rolled_back(self.p)
  answer
}

///|
impl @postgres.Migrating for Process with fn lock(self) {
  self.take("lock")
  self.world.holder = self.p
}

///|
impl @postgres.Migrating for Process with fn prepare(self) {
  self.take("prepare")
  self.world.txmade[self.p - 1] = true
}

///|
impl @postgres.Migrating for Process with fn version(self) {
  self.take("version")
  // Under the lock the transaction reads what is committed: the version,
  // 0 in the tables it made itself.
  self.world.txat[self.p - 1] = self.world.version
  self.world.version
}

///|
impl @postgres.Migrating for Process with fn run(self, step) {
  self.take("run")
  self.world.txran[self.p - 1] = steps.search(step).unwrap()
}

///|
impl @postgres.Migrating for Process with fn set_version(self, version) {
  self.take("set")
  self.world.txset[self.p - 1] = version
}

///|
/// The migrations: each step's SQL, only told apart.
let steps : Array[String] = Array::makei(STEPS, n => "step \{n + 1}")

///|
/// Process `p` opening the store, until it returns or crashes.
async fn opening(world : World, p : Int32) -> Unit {
  let answer = try {
    @postgres.migrate({ world, p, }, steps) |> ignore
    "done"
  } catch {
    Crashed => "crashed"
    error => "raised \{error}"
  }
  world.parked.put((p, answer))
}

///|
/// One run of the seed `seed`: each line a step, the last the verdict.
async fn simulate(seed : String) -> Array[Json] {
  let random = Random::seeded(seed)
  let world = World::new()
  let lines : Array[Json] = []
  @async.with_task_group(group => {
    let start = p => group.spawn_bg(() => opening(world, p))
    for p in 1..<=PROCESSES {
      start(p)
      let (_, at) = world.parked.get()
      world.pc[p - 1] = at
    }
    for step = 1; ; step = step + 1 {
      // Each process that can move: one waiting for the lock another
      // holds cannot, nor one whose opening returned.
      let movable = Array::makei(PROCESSES, i => i + 1).filter(p => {
        let pc = world.pc[p - 1]
        pc != "done" && !(pc == "lock" && world.holder != 0)
      })
      if movable.is_empty() {
        if !world.pc.iter().all(pc => pc == "done") {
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
      let pc = world.pc[p - 1]
      let event = if pc == "crashed" {
        world.rolled_back(p)
        start(p)
        "restart"
      } else if world.crashes < CRASHES && random.below(8) == 0 {
        world.crashes += 1
        world.rolled_back(p)
        world.go[p - 1].put(false)
        "crash"
      } else {
        world.go[p - 1].put(true)
        pc
      }
      let (_, at) = world.parked.get()
      world.pc[p - 1] = at
      let holds = world.migrated_once()
      lines.push({
        "step": @json.to_json(step),
        "event": "p\{p} \{event}",
        "state": world.state(),
        "checked": @json.to_json(
          if world.migrating() {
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
