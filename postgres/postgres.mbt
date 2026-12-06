///|
/// Why the store refused: each is a refusal of the tool's, its code named
/// beside it.
#derive(Eq, Debug)
pub(all) suberror StoreError {
  /// `store_newer`: the store is at a version newer than the tool knows.
  Newer(version~ : Int32, known~ : Int32)
  /// `cursor_expired`: changes after the cursor were pruned.
  Expired(since~ : String)
  /// `usage`: the cursor is not one the tool handed out.
  NotACursor(String)
  /// `bad_store`: the URL is not one the driver reaches, or Postgres could
  /// not be reached, read or written.
  Failed(String)
  /// `no_store_url`: neither `--db` nor `<NAME>_DB` names the store.
  NoUrl
}

///|
/// How long the changes are kept, by default: 30 days, in seconds. The
/// store's config holds the value it prunes by.
pub const RETENTION : Int32 = 2592000

///|
/// The key of the advisory lock each migration step takes, the same in
/// every process that opens a store.
const MIGRATING : Int64 = 7_461_646_563_696_201

///|
/// The tables the runtime keeps beside the tool's own: the store's
/// version, the changes, and the store's config.
let runtime_tables : String =
  #|CREATE TABLE IF NOT EXISTS store_version (
  #|  one BOOLEAN PRIMARY KEY DEFAULT TRUE CHECK (one),
  #|  version INTEGER NOT NULL
  #|);
  #|INSERT INTO store_version VALUES (TRUE, 0) ON CONFLICT DO NOTHING;
  #|CREATE TABLE IF NOT EXISTS changes (
  #|  cursor BIGSERIAL PRIMARY KEY,
  #|  at TEXT NOT NULL,
  #|  kind TEXT NOT NULL,
  #|  id TEXT NOT NULL,
  #|  "from" TEXT,
  #|  "to" TEXT
  #|);
  #|CREATE TABLE IF NOT EXISTS store_config (
  #|  key TEXT PRIMARY KEY,
  #|  value BIGINT NOT NULL
  #|);

///|
/// Now, as the text a change's `at` holds: UTC to the millisecond, as
/// SQLite's `strftime` writes it, so the two stores' changes read alike.
let now : String = "to_char(clock_timestamp() AT TIME ZONE 'UTC', 'YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"')"

///|
/// A tool's own store, migrated: where it is. Each read and write connects
/// on its own, so nothing is held between them.
struct Store {
  config : @client.Config
}

///|
/// Opens the store the connection string `url` names
/// (`postgres://<user>[:<password>]@<host>[:<port>]/<database>[?sslmode=…]`)
/// and migrates it (`migrate`). A store newer than `migrations` is refused
/// `Newer`, never written; an empty `url`, `NoUrl`.
pub async fn open(
  url : String,
  migrations~ : Array[String],
) -> Store raise StoreError {
  let store = { config: config(url), }
  let known = migrations.length()
  let reached = guarded(() => {
    session(store.config, client => migrate({ client, tx: None, }, migrations))
  })
  if reached > known {
    raise Newer(version=reached, known~)
  }
  store
}

///|
/// Where `migrate` runs: Postgres, or the simulation's stand-in of it
/// (`sim/`), which chooses the order of every process's steps and where
/// one crashes.
pub(open) trait Migrating {
  /// The store's version, read without a lock: `None` while it has no
  /// `store_version`.
  async fn current(Self) -> Int32?
  /// `body` in one transaction: committed when it returns, rolled back
  /// when it raises.
  async fn transaction(Self, async (Self) -> Int32) -> Int32
  /// Waits for the advisory lock every migration step takes, held until
  /// the transaction ends.
  async fn lock(Self) -> Unit
  /// Makes the runtime's tables where they are not, `store_version` at 0.
  async fn prepare(Self) -> Unit
  /// The store's version, read in the transaction.
  async fn version(Self) -> Int32
  /// Runs one step of the tool's migrations.
  async fn run(Self, String) -> Unit
  /// Sets the store's version.
  async fn set_version(Self, Int32) -> Unit
}

///|
/// Migrates the store: step `n` of `migrations` takes it from
/// `store_version` `n - 1` to `n`, each step in a transaction of its own
/// that takes the advisory lock and reads the version again under it, so
/// processes that open it at once migrate it once. Answers the version it
/// leaves the store at, which is newer than `migrations` only when the
/// store was.
pub async fn[S : Migrating] migrate(
  store : S,
  migrations : Array[String],
) -> Int32 {
  let known = migrations.length()
  if store.current() is Some(version) && version >= known {
    return version
  }
  for ;; {
    // Each transaction answers the version it leaves the store at.
    let at = store.transaction(tx => {
      tx.lock()
      tx.prepare()
      let at = tx.version()
      if at >= known {
        return at
      }
      tx.run(migrations[at])
      tx.set_version(at + 1)
      at + 1
    })
    if at >= known {
      return at
    }
  }
}

///|
/// Postgres's session, and in a transaction, the transaction.
priv struct Migrated {
  client : @client.Client
  tx : @client.Transaction?
}

///|
impl Migrating for Migrated with fn current(self) {
  let made : Bool = self.client
    .query_one("SELECT to_regclass('store_version') IS NOT NULL")
    .get(0)
  if !made {
    return None
  }
  Some(self.client.query_one("SELECT version FROM store_version").get(0))
}

///|
impl Migrating for Migrated with fn transaction(self, body) {
  transaction(self.client, tx => body({ client: self.client, tx: Some(tx), }))
}

///|
impl Migrating for Migrated with fn lock(self) {
  self.tx
  .unwrap()
  .execute("SELECT pg_advisory_xact_lock($1)", params=[MIGRATING])
  |> ignore
}

///|
impl Migrating for Migrated with fn prepare(self) {
  let tx = self.tx.unwrap()
  tx.batch_execute(runtime_tables)
  tx.execute(
    "INSERT INTO store_config VALUES ('retention_seconds', $1), ('pruned_through', 0) ON CONFLICT DO NOTHING",
    params=[RETENTION.to_int64()],
  )
  |> ignore
}

///|
impl Migrating for Migrated with fn version(self) {
  self.tx.unwrap().query("SELECT version FROM store_version").one().get(0)
}

///|
impl Migrating for Migrated with fn run(self, step) {
  self.tx.unwrap().batch_execute(step)
}

///|
impl Migrating for Migrated with fn set_version(self, version) {
  self.tx
  .unwrap()
  .execute("UPDATE store_version SET version = $1", params=[version])
  |> ignore
}

///|
/// A read or write in progress: one transaction.
struct Tx {
  tx : @client.Transaction
  mut changed : Bool
}

///|
/// Answers a read: `body` in one `REPEATABLE READ` transaction, so what it
/// reads, the cursor among it, is one moment of the store.
pub async fn[T] Store::read(
  self : Store,
  body : async (Tx) -> T,
) -> T raise StoreError {
  guarded(() => {
    session(self.config, client => {
      transaction(
        client,
        tx => body({ tx, changed: false, }),
        isolation=RepeatableRead,
      )
    })
  })
}

///|
/// Answers a write: `body` in one transaction, committed when it returns,
/// rolled back when it raises, and with `dry_run` rolled back always: the
/// dry run answers as the write would, and writes nothing. A write that
/// reads first locks what it decides from before it reads: `SELECT … FOR
/// UPDATE` for rows that exist, `Tx::lock` when it decides from rows that
/// may not. Answers `body`'s answer and whether the write changed
/// something, as `Tx::change` recorded it.
pub async fn[T] Store::write(
  self : Store,
  body : async (Tx) -> T,
  dry_run~ : Bool,
) -> (T, Bool) raise StoreError {
  guarded(() => {
    session(self.config, client => {
      transaction(
        client,
        tx => {
          let tx = { tx, changed: false, }
          (body(tx), tx.changed)
        },
        rollback=dry_run,
      )
    })
  })
}

///|
/// The rows `sql` answers with `params` (`$1`, `$2`, …), in this
/// transaction.
pub async fn Tx::query(
  self : Tx,
  sql : String,
  params : Array[&@client.ToSql],
) -> Array[@client.Row] {
  self.tx.query(sql, params~).collect()
}

///|
/// Runs `sql` with `params` (`$1`, `$2`, …), in this transaction.
pub async fn Tx::execute(
  self : Tx,
  sql : String,
  params : Array[&@client.ToSql],
) -> Unit {
  self.tx.execute(sql, params~) |> ignore
}

///|
/// Locks `table` until this transaction ends, `SHARE ROW EXCLUSIVE`: no
/// other write changes it meanwhile, while reads go on. A write that
/// decides from rows that may not exist takes it before it reads.
pub async fn Tx::lock(self : Tx, table : String) -> Unit {
  self.tx.batch_execute("LOCK TABLE \"\{table}\" IN SHARE ROW EXCLUSIVE MODE")
}

///|
/// Records that this write took the thing `kind` `id` from `from` to `to`,
/// its JSON before and after, `None` for one created or deleted: a row of
/// `changes`, in this transaction. Equal ones change nothing and append
/// nothing. The first change of a write locks `changes` until it commits,
/// so cursors commit in the order they are handed out, and prunes the
/// changes older than the store's retention.
pub async fn Tx::change(
  self : Tx,
  kind~ : String,
  id~ : String,
  from~ : Json?,
  to~ : Json?,
) -> Unit {
  if from == to {
    return
  }
  if !self.changed {
    self.lock("changes")
    prune(self)
  }
  self.changed = true
  let text = (json : Json?) => json.map(json => json.stringify())
  self.execute(
    "INSERT INTO changes (at, kind, id, \"from\", \"to\") VALUES (\{now}, $1, $2, $3, $4)",
    [kind, id, text(from), text(to)],
  )
}

///|
/// Deletes the changes at or before now less the retention, and records the
/// last cursor deleted, so a `since` before it is refused.
async fn prune(tx : Tx) -> Unit {
  let last : Int64? = tx.query(
    (
      #|SELECT MAX(cursor) FROM changes WHERE at <= to_char(
      #|  clock_timestamp() AT TIME ZONE 'UTC'
      #|    - (SELECT value FROM store_config WHERE key = 'retention_seconds') * INTERVAL '1 second',
      #|  'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')
    ),
    [],
  )[0].get(0)
  guard last is Some(last) else { return }
  tx.execute("DELETE FROM changes WHERE cursor <= $1", [last])
  tx.execute(
    "UPDATE store_config SET value = GREATEST(value, $1) WHERE key = 'pruned_through'",
    [last],
  )
}

///|
/// The store's cursor, read in this transaction: where `changes --since`
/// follows on from. Opaque to its caller.
pub async fn Tx::cursor(self : Tx) -> String {
  let cursor : Int64 = self.query(
    "SELECT GREATEST(COALESCE(MAX(cursor), 0), (SELECT value FROM store_config WHERE key = 'pruned_through')) FROM changes",
    [],
  )[0].get(0)
  cursor.to_string()
}

///|
/// The changes after the cursor `since`, in order, each
/// `{cursor, at, kind, id, from, to}`, and the store's cursor; with no
/// `since`, every change kept. A cursor older than what is kept is refused
/// `Expired`, one the tool never handed out `NotACursor`.
pub async fn Store::changes(
  self : Store,
  since : String?,
) -> (Array[Json], String) raise StoreError {
  let after = match since {
    None => -1L
    Some(since) => cursor_of(since)
  }
  let read = self.read(tx => {
    let pruned : Int64 = tx.query(
      "SELECT value FROM store_config WHERE key = 'pruned_through'",
      [],
    )[0].get(0)
    if after >= 0L && after < pruned {
      return None
    }
    let rows = tx.query(
      "SELECT cursor, at, kind, id, \"from\", \"to\" FROM changes WHERE cursor > $1 ORDER BY cursor",
      [after],
    )
    Some((rows.map(change), tx.cursor()))
  })
  match (read, since) {
    (Some(read), _) => read
    (None, since) => raise Expired(since=since.unwrap_or(""))
  }
}

///|
/// `since` read as a cursor the store handed out.
fn cursor_of(since : String) -> Int64 raise StoreError {
  if since.length() == 0 || since.length() > 18 {
    raise NotACursor(since)
  }
  let mut n = 0L
  for c in since {
    guard c is ('0'..<='9') else { raise NotACursor(since) }
    n = n * 10L + (c.to_int() - '0'.to_int()).to_int64()
  }
  n
}

///|
/// A row of `changes`, as JSON: `from` and `to` the JSON they hold.
fn change(row : @client.Row) -> Json raise {
  let json = (i : Int32) => {
    let text : String? = row.get(i)
    match text {
      Some(text) => @json.parse(text)
      None => Json::null()
    }
  }
  let cursor : Int64 = row.get(0)
  let at : String = row.get(1)
  let kind : String = row.get(2)
  let id : String = row.get(3)
  {
    "cursor": Json::string(cursor.to_string()),
    "at": Json::string(at),
    "kind": Json::string(kind),
    "id": Json::string(id),
    "from": json(4),
    "to": json(5),
  }
}

///|
/// The whole store as JSON, read in one transaction:
/// `{"version": <store_version>, "tables": {"<table>": [{"<column>": …}]}}`,
/// every table of its schema, the runtime's among them, each row by its
/// columns. So the store is never a database only the tool understands.
pub async fn Store::dump(self : Store) -> Json raise StoreError {
  self.read(tx => {
    let tables : Map[String, Json] = Map([])
    let names = tx.query(
      "SELECT tablename FROM pg_tables WHERE schemaname = current_schema() ORDER BY tablename",
      [],
    )
    for name in names {
      let name : String = name.get(0)
      let rows : String = tx.query(
        "SELECT COALESCE(json_agg(t), '[]')::text FROM \"\{name}\" t",
        [],
      )[0].get(0)
      tables[name] = @json.parse(rows)
    }
    let version : Int32 = tx.query("SELECT version FROM store_version", [])[0].get(
      0,
    )
    { "version": Json::number(version.to_double()), "tables": tables }
  })
}

///|
/// The driver's configuration of the connection string `url`: its user,
/// password, host, port, database, and the parameters `sslmode`
/// (`disable`, `verify-ca`, `verify-full`, the default), `sslrootcert` and
/// `application_name`. The driver connects over TCP: a host that is a
/// socket's directory is refused.
fn config(url : String) -> @client.Config raise StoreError {
  if url == "" {
    raise NoUrl
  }
  let bad = (why : String) => Failed("`\{redacted(url)}`: \{why}")
  let rest = match url.strip_prefix("postgres://") {
    Some(rest) => rest
    None =>
      match url.strip_prefix("postgresql://") {
        Some(rest) => rest
        None => raise bad("not a `postgres://` URL")
      }
  }
  let (rest, query) = match rest.find("?") {
    Some(i) => (rest[:i], rest[i + 1:])
    None => (rest, "")
  }
  let (authority, database) = match rest.find("/") {
    Some(i) => (rest[:i], decoded(rest[i + 1:]))
    None => (rest, "")
  }
  let (userinfo, hostport) = match authority.rev_find("@") {
    Some(i) => (authority[:i], authority[i + 1:])
    None => ("", authority)
  }
  let (user, password) = match userinfo.find(":") {
    Some(i) => (decoded(userinfo[:i]), Some(decoded(userinfo[i + 1:])))
    None => (decoded(userinfo), None)
  }
  if user == "" {
    raise bad("names no user")
  }
  let (host, port) = match hostport.rev_find(":") {
    Some(i) if !hostport[i:].contains("]") =>
      (hostport[:i].to_owned(), port_of(hostport[i + 1:].to_owned()))
    _ => (hostport.to_owned(), Some(5432))
  }
  let host = host.trim(chars="[]").to_owned()
  guard port is Some(port) else { raise bad("its port is not a number") }
  let mut ssl_mode : @client.SslMode = VerifyFull
  let mut root_cert = None
  let mut application_name = ""
  for pair in query.split("&") {
    if pair == "" {
      continue
    }
    let (key, value) = match pair.find("=") {
      Some(i) => (pair[:i].to_owned(), decoded(pair[i + 1:]))
      None => (pair.to_owned(), "")
    }
    match (key, value) {
      ("sslmode", "disable") => ssl_mode = Disable
      ("sslmode", "verify-ca") => ssl_mode = VerifyCa
      ("sslmode", "verify-full") => ssl_mode = VerifyFull
      ("sslmode", other) =>
        raise bad(
          "sslmode `\{other}` is none the driver takes: `disable`, `verify-ca` or `verify-full`",
        )
      ("sslrootcert", value) => root_cert = Some(value)
      ("application_name", value) => application_name = value
      ("host", _) =>
        raise bad(
          "the driver connects over TCP: give the server's host and port, not a socket's directory",
        )
      (key, _) => raise bad("`\{key}` is no parameter the driver takes")
    }
  }
  if host == "" || host.has_prefix("/") {
    raise bad("names no host: the driver connects over TCP, to a host and port")
  }
  let database = if database == "" { user } else { database }
  @client.Config::Config(
    host,
    port~,
    user~,
    database~,
    password?,
    ssl_mode~,
    ssl_root_cert?=root_cert,
    application_name~,
  )
}

///|
/// `url` with its password hidden, as a refusal names it.
pub fn redacted(url : String) -> String {
  guard url.find("://") is Some(scheme) else { return url }
  let rest = url[scheme + 3:]
  let end = rest.find("/").unwrap_or(rest.length())
  guard rest[:end].rev_find("@") is Some(at) &&
    rest[:at].find(":") is Some(colon) else {
    return url
  }
  "\{url[:scheme + 3]}\{rest[:colon]}:***\{rest[at:]}"
}

///|
/// `text` read as a port, if it is one.
fn port_of(text : String) -> Int32? {
  let n = @string.parse_int(text) catch { _ => 0 }
  if n > 0 && n < 65536 {
    Some(n)
  } else {
    None
  }
}

///|
/// `text` with each `%XX` read as the byte it names.
fn decoded(text : StringView) -> String {
  let bytes = Buffer()
  let source = @utf8.encode(text)
  let mut i = 0
  while i < source.length() {
    if source[i] == b'%' && i + 2 < source.length() {
      match (digit(source[i + 1]), digit(source[i + 2])) {
        (Some(high), Some(low)) => {
          bytes.write_byte((high * 16 + low).to_byte())
          i += 3
          continue
        }
        _ => ()
      }
    }
    bytes.write_byte(source[i])
    i += 1
  }
  @utf8.decode_lossy(bytes.to_bytes())
}

///|
/// The value of the hexadecimal digit `byte`, if it is one.
fn digit(byte : Byte) -> Int32? {
  match byte {
    b'0'..<=b'9' => Some(byte.to_int() - '0'.to_int())
    b'a'..<=b'f' => Some(byte.to_int() - 'a'.to_int() + 10)
    b'A'..<=b'F' => Some(byte.to_int() - 'A'.to_int() + 10)
    _ => None
  }
}

///|
/// Runs `body` on a session of its own to the server `config` names,
/// closed once `body` returns or raises.
async fn[T] session(
  config : @client.Config,
  body : async (@client.Client) -> T,
) -> T {
  let (client, executor) = @client.Client::create(config)
  let mut answer = None
  @async.with_task_group(group => {
    group.spawn_bg(no_wait=true, () => executor.run())
    defer client.close()
    client.ready()
    answer = Some(body(client))
  })
  answer.unwrap()
}

///|
/// Runs `body` in one transaction at `isolation` (`READ COMMITTED` unless
/// it says otherwise): committed when it returns, or rolled back with
/// `rollback`; rolled back when it raises.
async fn[T] transaction(
  client : @client.Client,
  body : async (@client.Transaction) -> T,
  isolation? : @client.IsolationLevel,
  rollback~ : Bool = false,
) -> T {
  let tx = client.transaction(
    options=@client.TransactionOptions::TransactionOptions(
      isolation_level?=isolation,
    ),
  )
  errdefer @async.protect_from_cancel(() => tx.rollback() catch { _ => () })
  let answer = body(tx)
  if rollback {
    tx.rollback()
  } else {
    tx.commit()
  }
  answer
}

///|
/// `body`, its driver's errors raised as `Failed`.
async fn[T] guarded(body : async () -> T) -> T raise StoreError {
  body() catch {
    error => raise Failed(error.to_string())
  }
}

///|
/// Runs `body` on a throwaway cluster of its own, given its URL: `initdb`
/// into a temp directory and `pg_ctl` started there, listening on a free
/// loopback port, since the driver connects over TCP; stopped and removed
/// once `body` returns or raises. So a test needs no server, no container
/// and no account, and shares none with another test. `initdb` and
/// `pg_ctl` are found on `PATH`.
pub async fn with_cluster(body : async (String) -> Unit) -> Unit {
  let root = @fs.tmpdir(prefix="tide-cli-pg-")
  defer @async.protect_from_cancel(() => removed(root))
  let data = "\{root}/data"
  ran("initdb", [
    "-D", data, "-U", "postgres", "-A", "trust", "-E", "UTF8", "--no-sync",
  ])
  @fs.write_text(
    "\{data}/postgresql.conf",
    (
      #|listen_addresses = '127.0.0.1'
      #|unix_socket_directories = ''
      #|fsync = off
      #|synchronous_commit = off
      #|full_page_writes = off
      #|
    ),
    append=true,
  )
  let port = started(data)
  defer @async.protect_from_cancel(() => stop(data))
  body("postgres://postgres@127.0.0.1:\{port}/postgres?sslmode=disable")
}

///|
/// Starts the cluster at `data` on a free loopback port, trying another
/// when one is taken: the port it listens on.
async fn started(data : String) -> Int32 {
  let mut seed = @async.now()
  for byte in @utf8.encode(data) {
    seed = seed * 31L + byte.to_int64()
  }
  let mut last = ""
  for attempt in 0..<8 {
    let port = 20000 +
      ((seed + attempt.to_int64() * 7919L).abs() % 40000L).to_int()
    // What pg_ctl says goes to a file, not a pipe: on Windows the server it
    // starts inherits pg_ctl's handles, and a pipe it holds would never end.
    let said = "\{data}/pg_ctl.log"
    let start = @process.run(
      "pg_ctl",
      ["-D", data, "-l", "\{data}/log", "-w", "-o", "-p \{port}", "start"],
      stdout=ToFile(said),
      stderr=DuplicateStdout,
      accepted_exit_code=_ => true,
    )
    if start.exit_code == 0 {
      return port
    }
    last = @fs.read_text(said)
  }
  fail("pg_ctl started no cluster at `\{data}`: \{last}")
}

///|
/// Stops the cluster at `data` at once: it is thrown away.
async fn stop(data : String) -> Unit {
  @process.run(
    "pg_ctl",
    ["-D", data, "-m", "immediate", "-w", "stop"],
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  |> ignore
}

///|
/// Removes the cluster's `root`, retried for up to 30 s. `pg_ctl stop -w`
/// waits only until `postmaster.pid` is gone, which the server removes
/// before it exits; on Windows it holds `data` until then (its working
/// directory), as does the shell `pg_ctl` started it through `data/log`, and
/// a removal raises `being used by another process`. Past the bound, the
/// last removal's error, naming what is still held, is raised.
async fn removed(root : String) -> Unit {
  let bound = 30_000L
  let deadline = @async.now() + bound
  while true {
    try @fs.remove(root, recursive=true) catch {
      error =>
        if @async.now() >= deadline {
          fail(
            "`\{root}` still held \{bound / 1000L} s after its cluster stopped: \{error}",
          )
        }
    } noraise {
      _ => return
    }
    @async.sleep(100)
  }
}

///|
/// Runs `command` with `args`, raising what it said when it fails.
async fn ran(command : String, args : Array[String]) -> Unit {
  let run = @process.run(command, args, stdout=Collect, stderr=Collect, accepted_exit_code=_ => {
    true
  })
  if run.exit_code != 0 {
    fail("`\{command}` exited \{run.exit_code}: \{run.stderr_text()}")
  }
}
