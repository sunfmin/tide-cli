///|
/// How many processes open each new store at once, and how many stores, one
/// every `EVERY_MS`. With `open` not waiting for the lock itself, 137 to 202
/// of 800 opens were refused, in each of 5 runs of 100 rounds.
const PROCESSES : Int32 = 8

///|
const ROUNDS : Int32 = 50

///|
const EVERY_MS : Int64 = 20

///|
/// Steps 2 and 3 each leave a row, and step 1 fails if run again.
let migrations : Array[String] = [
  "CREATE TABLE ran (step INTEGER)", "INSERT INTO ran VALUES (2)", "INSERT INTO ran VALUES (3)",
]

///|
/// One of the processes: opens each round's store in `root` at the moment
/// every other does, `EVERY_MS` a round after `start`, and prints a line
/// for each, `opened` or why it was refused.
async fn open_each(root : String, start : Int64) -> Unit {
  for round in 0..<ROUNDS {
    let wait = start + round.to_int64() * EVERY_MS - @async.now()
    if wait > 0 {
      @async.sleep(wait.to_int())
    }
    let store = @db.open("\{root}/\{round}.db", migrations~) catch {
      error => {
        println("race: store \{round} refused: \{Repr(error)}")
        continue
      }
    }
    store.close()
    println("race: opened")
  }
}

///|
/// Each process is this test run again, alone, with `RACE_ROOT` set: the
/// first test of this file, as `race_test.mbt:0-1` names it. Its stderr is
/// kept from moon, which reads a test's result there and would take the
/// process's for this one's.
async test "processes that open a new store at once are each let in and migrate it once" {
  if @env.get_env_var("RACE_ROOT") is Some(root) {
    let start = @env.get_env_var("RACE_START").unwrap()
    open_each(root, @string.parse_int64(start))
    return
  }
  @scratch.with_dir("race", async fn(root) {
    // Once every process has started.
    let start = @async.now() + 500
    let mut opened = 0
    let refused = []
    @async.with_task_group(group => {
      for _ in 0..<PROCESSES {
        group.spawn_bg(() => {
          let ran = @process.run(
            @env.args()[0],
            ["race_test.mbt:0-1"],
            extra_env={ "RACE_ROOT": root, "RACE_START": "\{start}" },
            stdout=Collect,
            stderr=Collect,
          )
          for line in ran.stdout_text().split("\n") {
            match line.trim().strip_prefix("race: ") {
              Some("opened") => opened += 1
              Some(why) => refused.push(why.to_owned())
              None => ()
            }
          }
        })
      }
    })
    assert_eq(refused, [])
    assert_eq(opened, PROCESSES * ROUNDS)
    for round in 0..<ROUNDS {
      let store = @db.open("\{root}/\{round}.db", migrations~)
      defer store.close()
      let ran = store.read(tx => tx.query("SELECT step FROM ran", []))
      assert_eq(ran.map(row => row.int(0)), [2, 3], msg="store \{round}")
      let journal = store.read(tx => tx.query("PRAGMA journal_mode", []))
      assert_eq(journal[0].text(0), "wal", msg="store \{round}")
    }
  })
}

///|
async test "a new store held locked past the busy timeout is refused, once it is past" {
  @scratch.with_dir("held", async fn(root) {
    let path = "\{root}/held.db"
    let holder = @sqlite.SqliteDriver::open(path)
    defer holder.close()
    holder.exec_script("BEGIN IMMEDIATE")
    let started = @async.now()
    let refused = try @db.open(path, migrations~) catch {
      @db.Failed(why) => why
      error => fail("not Failed: \{Repr(error)}")
    } noraise {
      _ => fail("opened")
    }
    let took = @async.now() - started
    assert_true(refused.contains("database is locked"), msg=refused)
    assert_true(took >= 5_000L && took < 15_000L, msg="took \{took} ms")
  })
}

///|
async test "a newer store not in WAL is refused and not turned to it" {
  @scratch.with_dir("newer", async fn(root) {
    let path = "\{root}/newer.db"
    let other = @sqlite.SqliteDriver::open(path)
    defer other.close()
    other.exec_script("PRAGMA user_version = 9")
    let refused = try @db.open(path, migrations~) catch {
      error => error
    } noraise {
      _ => fail("opened")
    }
    assert_eq(refused, @db.Newer(version=9, known=3))
    let journal = other.query("PRAGMA journal_mode", [])
    assert_eq(journal[0].text(0), "delete")
  })
}
