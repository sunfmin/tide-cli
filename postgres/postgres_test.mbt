///|
/// The tests' store of notes (`@store.notes`) on Postgres, held to the
/// store contract (`@store.Contract`): with its URL.
priv struct Notes {
  url : String
  store : @postgres.Store
}

///|
/// A store of notes on a cluster of its own, which `body` uses and the test
/// then throws away.
async fn with_store(body : async (Notes) -> Unit) -> Unit {
  @postgres.with_cluster(url => {
    body({ url, store: @postgres.open(url, migrations=@store.notes), })
  })
}

///|
/// It decides from a row that may not exist, so it locks the table before
/// it reads.
impl @store.Contract for Notes with fn set(self, id, text, dry_run) {
  let (_, changed) = self.store.write(dry_run~, tx => {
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
impl @store.Contract for Notes with fn changes(self, since) {
  self.store.changes(since)
}

///|
impl @store.Contract for Notes with fn cursor(self) {
  self.store.read(tx => tx.cursor())
}

///|
impl @store.Contract for Notes with fn dump(self) {
  self.store.dump()
}

///|
impl @store.Contract for Notes with fn keep_none(self) {
  let (_, changed) = self.store.write(dry_run=false, tx => {
    tx.execute(
      "UPDATE store_config SET value = 0 WHERE key = 'retention_seconds'",
      [],
    )
  })
  changed
}

///|
impl @store.Contract for Notes with fn reopen(self, migrations, tables) {
  { url: self.url, store: @postgres.open(self.url, migrations~, tables~), }
}

///|
/// The store's export: a write would change it.
impl @store.Contract for Notes with fn image(self) {
  @utf8.encode(self.store.dump().stringify())
}

///|
impl @store.Contract for Notes with fn refusal(_, error) {
  match error {
    @postgres.Newer(version~, known~) => "store_newer \{version} \{known}"
    @postgres.Expired(since~) => "cursor_expired \{since}"
    @postgres.NotACursor(since) => "usage \{since}"
    @postgres.Failed(why) => "bad_store \{why}"
    error => "not refused: \{error}"
  }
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
  with_store(@store.dry_run_writes_nothing)
}

///|
async test "a write run twice appends one change" {
  with_store(@store.write_twice_changes_once)
}

///|
async test "changes --since a read's cursor misses none and repeats none" {
  with_store(@store.since_misses_none)
}

///|
async test "a store at a newer version is refused store_newer and not written" {
  with_store(@store.newer_refused_unwritten)
}

///|
async test "a --since older than the retention is refused cursor_expired" {
  with_store(@store.expired_refused)
}

///|
async test "opening migrates once, on the store's version, and export answers the store whole" {
  with_store(@store.migrates_once_and_exports)
}

///|
async test "opening makes another runtime's tables when missing, whatever the version" {
  with_store(@store.makes_other_tables)
}

///|
async test "the URL's user, database and application_name are read percent-decoded; the store's version is the table store_version" {
  with_store(notes => {
    // Opened again, its user and database spelled with `%XX` escapes of
    // each case: the same store.
    ignore(@store.Contract::set(notes, "a", "x", false))
    let encoded = notes.url
      .replace(old="postgres@", new="p%6fstgres@")
      .replace(old="/postgres?", new="/p%6Fstgr%65s?") +
      "&application_name=notes%20tool"
    assert_true(encoded.has_prefix("postgres://p%6fstgres@"))
    let store = @postgres.open(encoded, migrations=@store.notes)
    let named = store.read(tx => {
      tx.query("SELECT current_setting('application_name')", [])
    })
    let name : String = named[0].get(0)
    assert_eq(name, "notes tool")
    assert_eq(
      rows(store, "notes"),
      Some(Json::array([{ "id": "a", "text": "x" }])),
    )
    assert_eq(
      rows(store, "store_version"),
      Some(Json::array([{ "one": true, "version": 1 }])),
    )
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
  with_store(notes => {
    let store = notes.store
    // Each adds one to a counter it reads first: none is lost.
    ignore(@store.Contract::set(notes, "n", "0", false))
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
