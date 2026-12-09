///|
/// The migrations of the tests' store: a table of notes, by id.
let notes : Array[String] = [
  "CREATE TABLE notes (id TEXT PRIMARY KEY, text TEXT NOT NULL)",
]

///|
/// A store of notes on a cluster of its own, which `body` uses and the test
/// then throws away, with the store's URL.
async fn with_store(body : async (@postgres.Store, String) -> Unit) -> Unit {
  @postgres.with_cluster(url => body(@postgres.open(url, migrations=notes), url))
}

///|
/// A write of the tests' tool: the note `id` set to `text`, idempotent,
/// recording its change. It decides from a row that may not exist, so it
/// locks the table before it reads. Answers whether it changed the store.
async fn set(
  store : @postgres.Store,
  id : String,
  text : String,
  dry_run~ : Bool = false,
) -> Bool {
  let (_, changed) = store.write(dry_run~, tx => {
    tx.lock("notes")
    let before = tx.query("SELECT text FROM notes WHERE id = $1", [id])
    let from = before.get(0).map(row => Json::string(row.get(0)))
    tx.execute(
      "INSERT INTO notes VALUES ($1, $2) ON CONFLICT (id) DO UPDATE SET text = $2",
      [id, text],
    )
    tx.change(kind="note", id~, from~, to=Some(Json::string(text)))
  })
  changed
}

///|
/// The ids of `changes`, in order.
fn ids(changes : Array[Json]) -> Array[String] {
  changes.map(change => {
    guard change is Object(change) && change.get("id") is Some(String(id)) else {
      return "?"
    }
    id
  })
}

///|
/// The rows of `table` in the store's export.
async fn rows(store : @postgres.Store, table : String) -> Json? {
  guard store.dump() is Object(dumped) &&
    dumped.get("tables") is Some(Object(tables)) else {
    fail("not an export")
  }
  tables.get(table)
}

///|
async test "a dry run answers as the write would and writes nothing" {
  with_store((store, _) => {
    assert_true(set(store, "a", "x", dry_run=true))
    let (changes, cursor) = store.changes(None)
    assert_eq((changes, cursor), ([], "0"))
    assert_eq(rows(store, "notes"), Some(Json::array([])))
  })
}

///|
async test "a write run twice appends one change" {
  with_store((store, _) => {
    assert_true(set(store, "a", "x"))
    assert_true(!set(store, "a", "x"))
    let (changes, cursor) = store.changes(None)
    assert_eq(cursor, "1")
    guard changes is [Object(change)] else { fail("not one change") }
    assert_eq(change.get("cursor"), Some(Json::string("1")))
    assert_eq(change.get("kind"), Some(Json::string("note")))
    assert_eq(change.get("from"), Some(Json::null()))
    assert_eq(change.get("to"), Some(Json::string("x")))
  })
}

///|
async test "changes --since a read's cursor misses none and repeats none" {
  with_store((store, _) => {
    ignore(set(store, "a", "1"))
    let cursor = store.read(tx => tx.cursor())
    ignore(set(store, "b", "1"))
    ignore(set(store, "a", "2"))
    let (changes, next) = store.changes(Some(cursor))
    assert_eq(ids(changes), ["b", "a"])
    assert_eq(store.changes(Some(next)), ([], next))
  })
}

///|
async test "a store at a newer store_version is refused store_newer and not written" {
  with_store((store, url) => {
    ignore(set(store, "a", "x"))
    let before = store.dump()
    let refused = try {
      @postgres.open(url, migrations=[]) |> ignore
      None
    } catch {
      error => Some(error)
    }
    assert_eq(refused, Some(Newer(version=1, known=0)))
    assert_eq(store.dump(), before)
  })
}

///|
async test "a --since older than the retention is refused cursor_expired" {
  with_store((store, _) => {
    ignore(set(store, "a", "1"))
    let kept = store.read(tx => tx.cursor())
    let (_, changed) = store.write(dry_run=false, tx => {
      tx.execute(
        "UPDATE store_config SET value = 0 WHERE key = 'retention_seconds'",
        [],
      )
    })
    assert_true(!changed)
    // The next write prunes every change before it.
    ignore(set(store, "b", "1"))
    assert_eq(refusal(() => store.changes(Some("0"))), Some(Expired(since="0")))
    // The last cursor pruned still follows on, missing nothing.
    assert_eq(ids(store.changes(Some(kept)).0), ["b"])
    assert_eq(refusal(() => store.changes(Some("x1"))), Some(NotACursor("x1")))
  })
}

///|
async test "opening migrates once, on store_version, and export answers the store whole; the URL's user, database and application_name are read percent-decoded" {
  with_store((store, url) => {
    ignore(set(store, "a", "x"))
    // Opened again with one more step, its user and database spelled with
    // `%XX` escapes of each case: only that step runs, on the same store.
    let encoded = url
      .replace(old="postgres@", new="p%6fstgres@")
      .replace(old="/postgres?", new="/p%6Fstgr%65s?") +
      "&application_name=notes%20tool"
    assert_true(encoded.has_prefix("postgres://p%6fstgres@"))
    let more = [..notes, "ALTER TABLE notes ADD COLUMN n INTEGER"]
    let store = @postgres.open(encoded, migrations=more)
    let named = store.read(tx => {
      tx.query("SELECT current_setting('application_name')", [])
    })
    let name : String = named[0].get(0)
    assert_eq(name, "notes tool")
    guard store.dump() is Object(dumped) &&
      dumped.get("tables") is Some(Object(tables)) else {
      fail("not an export")
    }
    assert_eq(dumped.get("version"), Some(Json::number(2)))
    assert_eq(
      tables.get("notes"),
      Some(Json::array([{ "id": "a", "text": "x", "n": Json::null() }])),
    )
    assert_true(tables.contains("changes"))
    assert_true(tables.contains("store_config"))
    assert_true(tables.contains("store_version"))
  })
}

///|
async test "sessions that open one fresh database at once migrate it once" {
  @postgres.with_cluster(url => {
    // Each step fails when run twice: the table exists, the row is there.
    let steps = [
      "CREATE TABLE runs (step INTEGER PRIMARY KEY)", "INSERT INTO runs VALUES (2)",
      "INSERT INTO runs VALUES (3)",
    ]
    let opened = @async.all(
      Array::makei(8, _ => async fn() { @postgres.open(url, migrations=steps) }),
    )
    assert_eq(opened.length(), 8)
    assert_eq(
      rows(opened[0], "runs"),
      Some(Json::array([{ "step": 2 }, { "step": 3 }])),
    )
    guard opened[7].dump() is Object(dumped) else { fail("not an export") }
    assert_eq(dumped.get("version"), Some(Json::number(3)))
  })
}

///|
async test "a write that locks before it reads decides from what the other committed" {
  with_store((store, _) => {
    // Each adds one to a counter it reads first: none is lost.
    ignore(set(store, "n", "0"))
    @async.all(
      Array::makei(6, _ => {
        async fn() {
          store.write(dry_run=false, tx => {
            let row = tx.query(
              "SELECT text FROM notes WHERE id = 'n' FOR UPDATE",
              [],
            )
            let text : String = row[0].get(0)
            let n = @string.parse_int(text)
            tx.execute("UPDATE notes SET text = $1 WHERE id = 'n'", [
              (n + 1).to_string(),
            ])
          })
          |> ignore
        }
      }),
    )
    |> ignore
    assert_eq(rows(store, "notes"), Some([{ "id": "n", "text": "6" }]))
  })
}

///|
async test "a store without a URL is refused no_store_url; one the driver cannot reach, bad_store" {
  assert_eq(refusal(() => @postgres.open("", migrations=[])), Some(NoUrl))
  for
    case in [
      ("mysql://u@h/d", "not a `postgres://` URL"),
      ("postgres:///d", "names no user"),
      ("postgres://u@/d", "names no host"),
      ("postgres://u@h:x/d", "its port is not a number"),
      ("postgres://u@h/d?sslmode=prefer", "sslmode `prefer`"),
      ("postgres://u@h/d?host=/tmp", "not a socket's directory"),
      ("postgres://u@h/d?port=1", "`port` is no parameter"),
    ] {
    let (url, said) = case
    guard refusal(() => @postgres.open(url, migrations=[])) is Some(Failed(why)) else {
      fail(url)
    }
    assert_true(why.has_prefix("`\{url}`: ") && why.contains(said), msg=why)
  }
  // A password is never named.
  guard refusal(() => {
      @postgres.open("postgres://u:secret@127.0.0.1:1/d?sslmode=disable", migrations=[])
    })
    is Some(Failed(why)) else {
    fail("reached a closed port")
  }
  assert_true(!why.contains("secret"), msg=why)
  assert_eq(
    @postgres.redacted("postgres://u:secret@h/d"),
    "postgres://u:***@h/d",
  )
}

///|
/// What `body` was refused for; `None` when it answered.
async fn[T] refusal(
  body : async () -> T raise @postgres.StoreError,
) -> @postgres.StoreError? {
  try {
    body() |> ignore
    None
  } catch {
    error => Some(error)
  }
}
