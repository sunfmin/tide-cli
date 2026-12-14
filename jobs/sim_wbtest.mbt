// The simulation of a job's lease (`truefit help`, `[sim]` in truefit.toml):
// two runners take on one job of two steps, each event chosen from the seed:
// a runner's claim, its step begun or checkpointed, its run finished, its
// beat; time passing; `job resume`; a runner stalled, resumed or killed. The
// runtime's own functions run each event against a store; the clock is the
// simulation's, the store's `job_clock_ms`, moved only by time passing. Each event prints one JSON
// line in the shape models/Lease.tla reads, then the verdict.

///|
/// The runners, by name and process id.
let sim_runners : Array[(String, Int32)] = [("r1", 1), ("r2", 2)]

///|
/// The job's steps, `1` to `sim_steps`.
let sim_steps : Int32 = 2

///|
/// The lease, and how far time moves at once: a lease beaten is past after
/// two moves, never at one, and never at its edge.
let sim_lease_ms : Int32 = 1500

///|
let sim_tick_ms : Int32 = 1000

///|
/// The invariant, by its one name: the model's `AJobPastItsLeaseReadsLost`.
let sim_invariant : String = "a-job-past-its-lease-reads-lost"

///|
/// A runner process as the simulation keeps it: where its run is (`idle`,
/// `begin`, `body`, `finish`), the step it is at, and whether it is `live`,
/// `stalled` or `dead`.
struct SimRunner {
  name : String
  pid : Int32
  mut pc : String
  mut at : Int32
  mut proc : String
}

///|
/// The seed's random source: splitmix64.
struct SimRand {
  mut state : UInt64
}

///|
fn SimRand::below(self : SimRand, n : Int32) -> Int32 {
  self.state = self.state + 0x9E3779B97F4A7C15UL
  let mut z = self.state
  z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL
  z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL
  z = z ^ (z >> 31)
  (z % n.to_uint64()).to_int()
}

///|
/// What the invariant reads of the store: the job's row (its status, runner,
/// lease in moves left), the steps done, and the status a reader sees.
struct SimStore {
  status : String
  runner : String
  lease : Int32
  done : Array[Bool]
  seen : String
}

///|
fn sim_read(store : @db.Store, id : String) -> SimStore raise {
  let row = store.read(tx => {
      tx.query(
        "SELECT status, runner, CASE WHEN lease_until IS NULL THEN 0 " +
        "ELSE MAX(0, (lease_until - \{now} + \{sim_tick_ms - 1}) / \{sim_tick_ms}) END " +
        "FROM jobs WHERE id = ?",
        [Text(id)],
      )
    })[0]
  let runner = if row.is_null(1) {
    "none"
  } else {
    let pid = row.int(1)
    sim_runners.filter(r => r.1 == pid)[0].0
  }
  let done = Array::makei(sim_steps, i => {
    store.read(tx => {
      tx.query(
        "SELECT COUNT(*) FROM job_steps WHERE job = ? AND name = ? AND done = 1",
        [Text(id), Text("\{i + 1}")],
      )
    })[0].int(0) ==
    1
  })
  {
    status: row.text(0),
    runner,
    lease: row.int(2),
    done,
    seen: state(store, id).status,
  }
}

///|
/// Runs the seed `seed` for at most `limit` events, waiting `delay` ms
/// after each move of time as a slow host might; answers its lines, the
/// verdict last.
async fn simulate(
  seed : UInt64,
  limit : Int32,
  delay~ : Int32 = 0,
) -> Array[Json] {
  let lines : Array[Json] = []
  @scratch.with_dir("sim", async fn(root) {
    let store = @db.open("\{root}/jobs.db", migrations=[], tables~)
    defer store.close()
    store.write(dry_run=false, tx => {
      tx.execute(
        "UPDATE store_config SET value = ? WHERE key = 'job_lease_ms'",
        [Int(sim_lease_ms)],
      )
      tx.execute("INSERT INTO store_config VALUES ('job_clock_ms', 0)", [])
    })
    |> ignore
    let id = queue(store, {})
    let rand = SimRand::{ state: seed, }
    let runners = sim_runners.map(r => SimRunner::{
      name: r.0,
      pid: r.1,
      pc: "idle",
      at: 1,
      proc: "live",
    })
    let job = Job::{ store, id, }
    let mut beaten = false
    // Time moved while the runner holding the job was not live.
    let mut quiet = false
    let rerun = Array::make(sim_steps, false)
    for step in 1..<=limit {
      let s = sim_read(store, id)
      let holder = runners.filter(r => r.name == s.runner).get(0)
      // The events that can happen now, each a name and what it does.
      let events : Array[(String, () -> Unit raise)] = []
      for r in runners {
        if r.proc == "live" {
          if r.pc == "idle" && (s.seen == "queued" || s.seen == "lost") {
            events.push(
              (
                "claim \{r.name}",
                () => {
                  guard claim(store, Some(id), r.pid, 1) is Some(_) else {
                    fail("a \{s.seen} job is not taken on")
                  }
                  r.pc = "begin"
                  r.at = 1
                  beaten = true
                  quiet = false
                },
              ),
            )
          }
          if r.pc == "begin" {
            events.push(
              (
                "begin \{r.name}",
                () => {
                  if r.at > sim_steps {
                    r.pc = "finish"
                  } else if job.begin("\{r.at}", true) == "done" {
                    r.at += 1
                  } else {
                    rerun[r.at - 1] = rerun[r.at - 1] || s.done[r.at - 1]
                    r.pc = "body"
                  }
                },
              ),
            )
          }
          if r.pc == "body" {
            events.push(
              (
                "checkpoint \{r.name}",
                () => {
                  job.checkpoint("\{r.at}")
                  r.at += 1
                  r.pc = "begin"
                },
              ),
            )
          }
          if r.pc == "finish" {
            events.push(
              (
                "finish \{r.name}",
                () => {
                  finish(store, id, r.pid, "done", Some({}), None)
                  r.pc = "idle"
                  r.at = 1
                },
              ),
            )
          }
          if r.pc != "idle" {
            events.push(
              (
                "beat \{r.name}",
                () => {
                  beat(store, id, r.pid)
                  if s.runner == r.name && s.status == "running" {
                    beaten = true
                    quiet = false
                  }
                },
              ),
            )
          }
          events.push(("stall \{r.name}", () => r.proc = "stalled"))
        }
        if r.proc == "stalled" {
          events.push(("resume \{r.name}", () => r.proc = "live"))
        }
        // At most one runner is killed, so one is left to take the job on.
        if r.proc != "dead" && !runners.any(o => o.proc == "dead") {
          events.push(("kill \{r.name}", () => r.proc = "dead"))
        }
      }
      // Time moves only past a beat its live runner owes.
      if s.status == "running" &&
        s.lease > 0 &&
        (holder.map(r => r.proc) != Some("live") || beaten) {
        events.push(
          (
            "tick",
            () => {
              store.write(dry_run=false, tx => {
                tx.execute(
                  "UPDATE store_config SET value = value + ? WHERE key = 'job_clock_ms'",
                  [Int(sim_tick_ms)],
                )
              })
              |> ignore
              beaten = false
              quiet = quiet || holder.map(r => r.proc) != Some("live")
            },
          ),
        )
      }
      if s.seen == "lost" {
        events.push(("job resume", () => requeue(store, id) |> ignore))
      }
      if events.is_empty() ||
        (
          s.status == "done" &&
          runners.all(r => r.pc == "idle" || r.proc == "dead")
        ) {
        break
      }
      let (event, deliver) = events[rand.below(events.length())]
      deliver() catch {
        error => {
          lines.push({
            "verdict": "fail",
            "invariant": sim_invariant,
            "step": ToJson::to_json(step),
            "panic": error.to_string(),
          })
          return lines
        }
      }
      if event == "tick" && delay > 0 {
        @async.sleep(delay)
      }
      let after = sim_read(store, id)
      let holds = (after.seen == "lost") ==
        (after.status == "running" && after.lease == 0) &&
        (after.seen != "lost" || quiet) &&
        !rerun.contains(true) &&
        (after.status != "done" || after.done.all(d => d))
      let about = after.seen == "running" ||
        after.seen == "lost" ||
        event.has_prefix("begin")
      let by_runner = (f : (SimRunner) -> Json) => {
        let m : Map[String, Json] = Map([])
        for r in runners {
          m[r.name] = f(r)
        }
        Json::object(m)
      }
      lines.push({
        "step": ToJson::to_json(step),
        "event": ToJson::to_json(event),
        "state": {
          "status": ToJson::to_json(after.status),
          "runner": ToJson::to_json(after.runner),
          "lease": ToJson::to_json(after.lease),
          "done": ToJson::to_json(after.done),
          "seen": ToJson::to_json(after.seen),
          "pc": by_runner(r => ToJson::to_json(r.pc)),
          "at": by_runner(r => ToJson::to_json(r.at)),
          "proc": by_runner(r => ToJson::to_json(r.proc)),
          "beaten": ToJson::to_json(beaten),
          "quiet": ToJson::to_json(quiet),
          "rerun": ToJson::to_json(rerun),
        },
        "checked": if about {
          [ToJson::to_json(sim_invariant)]
        } else {
          []
        },
      })
      if !holds {
        lines.push({
          "verdict": "fail",
          "invariant": sim_invariant,
          "step": ToJson::to_json(step),
        })
        return lines
      }
    }
    lines.push({ "verdict": "pass" })
    lines
  })
}

///|
/// With `TIDE_CLI_SIM_SEED` set, as `scripts/sim` runs it for truefit, the
/// seed's run printed line by line; without, the first seeds, each held to
/// pass.
async test "the simulation of a job's lease keeps a-job-past-its-lease-reads-lost" {
  // Read through a shell: the package imports no env, nor may the tools
  // its moon.pkg is copied into. `sh` from PATH, which on Windows is Git
  // Bash's.
  let seed = @process.run(
    "sh",
    ["-c", "printf %s \"${TIDE_CLI_SIM_SEED:-}\""],
    stdout=Collect,
  ).stdout_text()
  match seed {
    "" =>
      for seed in 1UL..<=20UL {
        let lines = simulate(seed, 60)
        assert_eq(lines.last(), Some({ "verdict": "pass" }))
      }
    seed => {
      // A seed truefit is given may hold letters: those are hashed (FNV-1a).
      let seed = @string.parse_uint64(seed) catch {
        _ =>
          seed
          .iter()
          .fold(init=14695981039346656037UL, (h, c) => {
            (h ^ c.to_int().to_uint64()) * 1099511628211UL
          })
      }
      for line in simulate(seed, 60) {
        println(line.stringify())
      }
    }
  }
}

///|
/// The wall clock does not reach the simulation: a seed run on a host slow
/// enough for a lease to pass between a move of time and the next read
/// prints the lines it prints at full speed.
async test "a seed decides the simulation of a job's lease however slow the host" {
  let seed = 1UL
  let fast = simulate(seed, 60)
  assert_true(fast.iter().any(l => l is { "event": "tick", .. }))
  assert_eq(simulate(seed, 60, delay=600), fast)
}
