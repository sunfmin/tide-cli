///|
/// What a capability is to the others: a store, of which a tool has one,
/// and whose files are the templates' `store` sections; an authenticator
/// of a caller, whose are their `auth` sections; or neither.
#derive(Eq)
priv enum Role {
  Store
  Authenticator
  Other
}

///|
/// One capability `add` adds: its name; its role; its runtime's files, each
/// path in the tool (tide-cli's own package, copied as it is) and what it
/// holds; the modules it imports into the tool's `moon.mod`, at the
/// versions tide-cli's own `moon.mod` pins; the capabilities it brings,
/// which `add` adds with it; and those it requires, which `add` refuses it
/// without.
priv struct Capability {
  name : String
  role : Role
  files : Array[(String, String)]
  modules : Array[String]
  brings : Array[String]
  requires : Array[String]
}

///|
/// Every capability `add` adds, each after those it brings and requires:
/// the order `add` takes them in, and the one home of what each is. The
/// runtime files are embedded by `moon.pkg`, which a test holds equal to
/// these. `postgres` imports `moonbitlang/async` for its driver's sake: at
/// the version pinned, the driver runs on `moonbitlang/core/async`, as the
/// tool does. `jobs` keeps its jobs in the store, and `job follow` is a
/// stream. An authenticator keeps its rows in `db`'s store and
/// authenticates `serve`'s requests; `support`'s users are `session`'s,
/// who answers them `operators'`.
let capabilities : Array[Capability] = [
  capability("db", (v_db_moon_pkg, v_db_db_mbt, v_db_db_test_mbt), role=Store, modules=[
    "moonbitstack/moonsqlite", "moonbitstack/moondb",
  ]),
  capability(
    "postgres",
    (v_postgres_moon_pkg, v_postgres_postgres_mbt, v_postgres_postgres_test_mbt),
    role=Store,
    modules=["moonbit-community/postgres", "moonbitlang/async"],
  ),
  capability(
    "serve",
    (v_serve_moon_pkg, v_serve_serve_mbt, v_serve_serve_test_mbt),
  ),
  capability(
    "stream",
    (v_stream_moon_pkg, v_stream_stream_mbt, v_stream_stream_test_mbt),
  ),
  capability(
    "jobs",
    (v_jobs_moon_pkg, v_jobs_jobs_mbt, v_jobs_jobs_wbtest_mbt),
    tests="_wbtest",
    brings=["db", "stream"],
  ),
  capability(
    "session",
    (v_session_moon_pkg, v_session_session_mbt, v_session_session_test_mbt),
    role=Authenticator,
    modules=["moonbitlang/x"],
    requires=["db", "serve"],
  ),
  capability(
    "operators",
    (
      v_operators_moon_pkg, v_operators_operators_mbt, v_operators_operators_test_mbt,
    ),
    role=Authenticator,
    modules=["moonbitlang/x"],
    requires=["db", "serve"],
  ),
  capability(
    "support",
    (v_support_moon_pkg, v_support_support_mbt, v_support_support_test_mbt),
    modules=["moonbitlang/x"],
    requires=["db", "serve", "session", "operators"],
  ),
  capability(
    "converge",
    (v_converge_moon_pkg, v_converge_converge_mbt, v_converge_converge_test_mbt),
  ),
]

///|
/// The capability `name`, its runtime the package `<name>/`: its
/// `moon.pkg`, its `<name>.mbt` and its tests, `<name><tests>.mbt`, holding
/// `runtime`'s three in that order.
fn capability(
  name : String,
  runtime : (String, String, String),
  role~ : Role = Other,
  tests~ : String = "_test",
  modules~ : Array[String] = [],
  brings~ : Array[String] = [],
  requires~ : Array[String] = [],
) -> Capability {
  let files = [
    ("\{name}/moon.pkg", runtime.0),
    ("\{name}/\{name}.mbt", runtime.1),
    ("\{name}/\{name}\{tests}.mbt", runtime.2),
  ]
  { name, role, files, modules, brings, requires, }
}

///|
/// The stores: a tool chooses one.
let stores : Array[String] = named(capabilities, Store)

///|
/// The capabilities that authenticate a caller: a tool chooses either or
/// both.
let authenticators : Array[String] = named(capabilities, Authenticator)

///|
/// The stores, as a sentence names any of them.
let any_store : String = quoted(stores).join(" or ")

///|
/// The names of the capabilities of `catalogue` whose role is `role`.
fn named(catalogue : Array[Capability], role : Role) -> Array[String] {
  catalogue.filter(c => c.role == role).map(c => c.name)
}

///|
/// The runtime the stores share, the package `store/` (ADR 0014): copied
/// with whichever store a tool has, its files marked `store`.
let store_files : Array[(String, String)] = [
  ("store/moon.pkg", v_store_moon_pkg),
  ("store/store.mbt", v_store_store_mbt),
  ("store/contract.mbt", v_store_contract_mbt),
]

///|
/// Each runtime file of the capabilities, and of the runtime the stores
/// share, as a row of `files_table`.
fn capability_files() -> Array[(String, String, Kind, String)] {
  [
    ..store_files.map(f => (f.0, f.1, Skeleton, "store")),
    ..capabilities
    .map(c => c.files.map(f => (f.0, f.1, Skeleton, c.name)))
    .flatten(),
  ]
}

///|
/// `names` each in backquotes.
fn quoted(names : Array[String]) -> Array[String] {
  names.map(n => "`\{n}`")
}

///|
/// The ties `pick` reads from each capability of `catalogue`, as a sentence
/// says them: the capabilities that pick the same ones named together,
/// `one` the verb for a capability alone and `many` for several, each tie
/// apart by `;`. Those that pick none are left out.
fn ties(
  catalogue : Array[Capability],
  one~ : String,
  many~ : String,
  pick : (Capability) -> Array[String],
) -> String {
  let groups : Array[(Array[String], Array[String])] = []
  for c in catalogue {
    let picked = pick(c)
    if picked.is_empty() {
      continue
    }
    match groups.iter().find_first(g => g.1 == picked) {
      Some(group) => group.0.push(c.name)
      None => groups.push(([c.name], picked))
    }
  }
  groups
  .map(g => {
    let verb = if g.0.length() == 1 { one } else { many }
    "\{listing(quoted(g.0))} \{verb} \{listing(quoted(g.1))}"
  })
  .join("; ")
}

///|
/// What each capability of `catalogue` requires: the manual's
/// `{const:REQUIRES}`.
fn requirements(catalogue : Array[Capability]) -> String {
  ties(catalogue, one="needs", many="need", c => c.requires)
}

///|
/// The pin of the module `name` in tide-cli's own `moon.mod`: `<name>@<version>`.
fn pin(name : String) -> String {
  // A line of the import block: its comment names modules too.
  let from = v_moon_mod.find("\n  \"\{name}@").map(i => i + 3).unwrap_or(0)
  v_moon_mod[from:].split(",").next().unwrap_or("").trim(chars="\"").to_owned()
}

///|
/// The manual's constants the catalogue answers, by name: `CAPABILITIES`,
/// those `add` adds; `STORES`, the stores; `BRINGS`, what each brings;
/// `REQUIRES`, what each requires; `STORE_BRINGS` and `STORE_REQUIRES`,
/// the stores among them; and `MODULES`, the modules each imports, pinned.
pub fn catalogue_constants() -> Array[(String, String)] {
  let store_only = (names : Array[String]) => {
    names.filter(n => stores.contains(n))
  }
  [
    ("CAPABILITIES", added()),
    ("STORES", any_store),
    ("BRINGS", ties(capabilities, one="brings", many="bring", c => c.brings)),
    ("REQUIRES", requirements(capabilities)),
    (
      "STORE_BRINGS",
      ties(capabilities, one="brings", many="bring", c => store_only(c.brings)),
    ),
    (
      "STORE_REQUIRES",
      ties(capabilities, one="needs", many="need", c => store_only(c.requires)),
    ),
    (
      "MODULES",
      ties(capabilities, one="imports", many="import", c => c.modules.map(pin)),
    ),
  ]
}
