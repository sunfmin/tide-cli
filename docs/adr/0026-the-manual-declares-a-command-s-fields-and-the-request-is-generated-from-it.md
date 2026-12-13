# The manual declares a command's fields, and the `Request` is generated from it

Supersedes ADR 0024. From skeleton 23 each argument of `@help.CommandHelp` declares its `Request` field: its type, its JSON key, the verbs that take it. `help handle` says how.

- **Generated, committed.** `Help::request_source` writes `core/request.mbt`: the `Request`, each `<Command>Verb`, and their JSON in `help handle`'s shape, `null` for `None`, an unknown key refused. `cmd/main`'s test holds it to the manual and, with `<NAME>_REQUEST=write`, writes it. Not at build time: the manual is in `cmd/main`, which needs the `Request` to build. `moon fmt` leaves the file out.
- **Argv.** `Help::request` reads argv into that JSON, so `main` has one arm for every command but the binary's own.

A command with two fields and no new `Answer` kind, added to a tool `tide-cli new` made, now touches `cmd/main/main.mbt`, `service/service.mbt` and the regenerated `core/request.mbt`: three files, not four, with `core/core.mbt` and `core/json.mbt` untouched. Generating the `Answer` stays a separate question: its computed and masked fields need code of their own.

`job`'s verbs now write only their own fields, `{"command": "job", "verb": "list"}` without `"id": null`; each variant's round trip is unchanged.

## A stale file, upgrade and doctor

- A `core/request.mbt` that differs from the manual fails the tool's own test in its gate, naming the command that writes it. `doctor` cannot run a manual, and says nothing of it.
- `upgrade` rewrites the file while its skeleton header's hash holds, and leaves it whenever it leaves `cmd/main/main.mbt`, naming that command. `add` writes it there too while it is the skeleton's as it stood: the core it writes names the capability's commands, so without them nothing compiles, that command neither; the manual, once integrated, writes the same file. A regenerated file has no skeleton header: the tool's own.
- One from a manual with commands of its own lacks the capability's just the same: `add` leaves it needing integration, its fix the diff of the skeleton's two, carried in by hand with no compile, then that command once the manual is integrated.
- A tool whose `Request` is written by hand keeps it, with no `doctor` finding. Adopting the generator is `help handle`'s last section; a key unlike its field's name keeps it with `key=`.
