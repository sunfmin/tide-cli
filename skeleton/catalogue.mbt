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
  {
    name: "db",
    role: Store,
    files: [
      ("db/moon.pkg", v_db_moon_pkg),
      ("db/db.mbt", v_db_db_mbt),
      ("db/db_test.mbt", v_db_db_test_mbt),
    ],
    modules: ["moonbitstack/moonsqlite", "moonbitstack/moondb"],
    brings: [],
    requires: [],
  },
  {
    name: "postgres",
    role: Store,
    files: [
      ("postgres/moon.pkg", v_postgres_moon_pkg),
      ("postgres/postgres.mbt", v_postgres_postgres_mbt),
      ("postgres/postgres_test.mbt", v_postgres_postgres_test_mbt),
    ],
    modules: ["moonbit-community/postgres", "moonbitlang/async"],
    brings: [],
    requires: [],
  },
  {
    name: "serve",
    role: Other,
    files: [
      ("serve/moon.pkg", v_serve_moon_pkg),
      ("serve/serve.mbt", v_serve_serve_mbt),
      ("serve/serve_test.mbt", v_serve_serve_test_mbt),
    ],
    modules: [],
    brings: [],
    requires: [],
  },
  {
    name: "stream",
    role: Other,
    files: [
      ("stream/moon.pkg", v_stream_moon_pkg),
      ("stream/stream.mbt", v_stream_stream_mbt),
      ("stream/stream_test.mbt", v_stream_stream_test_mbt),
    ],
    modules: [],
    brings: [],
    requires: [],
  },
  {
    name: "jobs",
    role: Other,
    files: [
      ("jobs/moon.pkg", v_jobs_moon_pkg),
      ("jobs/jobs.mbt", v_jobs_jobs_mbt),
      ("jobs/jobs_wbtest.mbt", v_jobs_jobs_wbtest_mbt),
    ],
    modules: [],
    brings: ["db", "stream"],
    requires: [],
  },
  {
    name: "session",
    role: Authenticator,
    files: [
      ("session/moon.pkg", v_session_moon_pkg),
      ("session/session.mbt", v_session_session_mbt),
      ("session/session_test.mbt", v_session_session_test_mbt),
    ],
    modules: ["moonbitlang/x"],
    brings: [],
    requires: ["db", "serve"],
  },
  {
    name: "operators",
    role: Authenticator,
    files: [
      ("operators/moon.pkg", v_operators_moon_pkg),
      ("operators/operators.mbt", v_operators_operators_mbt),
      ("operators/operators_test.mbt", v_operators_operators_test_mbt),
    ],
    modules: ["moonbitlang/x"],
    brings: [],
    requires: ["db", "serve"],
  },
  {
    name: "support",
    role: Other,
    files: [
      ("support/moon.pkg", v_support_moon_pkg),
      ("support/support.mbt", v_support_support_mbt),
      ("support/support_test.mbt", v_support_support_test_mbt),
    ],
    modules: ["moonbitlang/x"],
    brings: [],
    requires: ["db", "serve", "session", "operators"],
  },
]

///|
/// The stores: a tool chooses one.
let stores : Array[String] = named(capabilities, Store)

///|
/// The capabilities that authenticate a caller: a tool chooses either or
/// both.
let authenticators : Array[String] = named(capabilities, Authenticator)

///|
/// The names of the capabilities of `catalogue` whose role is `role`.
fn named(catalogue : Array[Capability], role : Role) -> Array[String] {
  catalogue.filter(c => c.role == role).map(c => c.name)
}

///|
/// Each runtime file of the capabilities, as a row of `files_table`.
fn capability_files() -> Array[(String, String, Kind, String)] {
  capabilities
  .map(c => c.files.map(f => (f.0, f.1, Skeleton, c.name)))
  .flatten()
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
    ("STORES", quoted(stores).join(" or ")),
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
