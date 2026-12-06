---
# Generated from `tide-cli help all`; never edit it by hand: change the help, then run `TIDE_CLI_SKILL=write moon test --target native rules`.
name: tide-cli
description: How every command-line tool (CLI) written in MoonBit is built here — read first by an AI agent, with pure packages proved by `moon prove`, a thin effect package, help as the only manual, one JSON object on stdout, no state in the process. Use whenever the user wants to build or design a CLI or command-line tool in MoonBit, wants a new subcommand of one, or is deciding such a CLI's output, errors or help. Load it together with any general design skill, since it fixes the structure those leave open.
---

# `tide-cli`

How every command-line tool (CLI) written in MoonBit is built here: read first by an AI agent, with pure packages proved by `moon prove`, a thin effect package, help as the only manual, one JSON object on stdout, no state in the process.

An agent knows a tool by three things: its `--help`, its stdout, its exit code. Those are the interface, and every rule in this manual exists to make them trustworthy. Each topic below is one part of the rules: run `tide-cli help <topic>` for one, or `tide-cli help all` for every one, in the order to read them, before you design or change a tool. Run `tide-cli help --help` first.

`tide-cli` answers its help in Markdown on stdout rather than as a JSON object: the one exception it makes to [the output contract](help:output). A refusal is one JSON object, `{"error": "…"}`, and exit 1. Its skill is this whole manual, not a few lines sending the agent here, so an agent without the tool installed still has every rule.

The rules are agent-cli's, the same rules for a tool written in Rust: where a rule holds for MoonBit as agent-cli words it, its topic is agent-cli's text; otherwise it is the rule in its MoonBit form. tide-cli does not set a tool up yet: `new`, `doctor`, `next`, `upgrade`, `add` and the capabilities' runtime come after this manual, so a tool is set up by hand, by these rules. How a tool is released is not decided yet, so this manual has no release topic.

## Usage

```
tide-cli <COMMAND>
```

## Commands

### Run by the agent

#### `tide-cli help`

Shows one topic of this manual, or all of it.

Run `tide-cli help all` before you design or change a tool: it prints every rule, in the order to read them. `tide-cli help <topic>` prints one, such as [the output contract](help:output). It reads nothing and writes nothing. It answers Markdown, not JSON; a topic that does not exist is refused, `{"error": "…"}` naming those that do, with exit 1.

##### Usage

```
tide-cli help [topic]
```

##### Arguments

- `[topic]`: The topic, or `all` for the whole manual; none answers the index.

## Topics

### `tide-cli help beliefs`

Six beliefs, from which every other rule follows.

1. **Decide purely, act thinly.** A decision is a function of its arguments and can be proved. An action touches the world and can only be tested. Keep them apart and make the second one small.
2. **A rule is a type, not a habit.** What a checker can refuse, nobody has to remember.
3. **One home per fact.** Everything else is derived from it or tested against it.
4. **The process holds nothing.** Truth lives in the world (files, other CLIs, the tool's own database) and is read again each request, never cached in memory.
5. **Answer; never ask, never help yourself.** Install nothing, log nobody in, prompt for nothing. Refuse, and give the line that fixes it.
6. **The reader is literal.** It does not guess, read source, or see colour.

### `tide-cli help packages`

A tool is one moon module in MoonBit: pure packages decide, one effect package acts, a thin binary carries the command to it.

- **Pure packages**, as many as the domain has parts. No I/O: a pure package imports nothing that reads or writes the world (`moonbitlang/core/env`, `moonbitlang/core/async` and its packages). Clock, environment and randomness arrive as arguments. Each sets `"proof-enabled": true` in its `moon.pkg` ([prove](help:prove)).
- **One effect package**, holding `async fn handle(Request) -> Answer` ([handle](help:handle)). It reads the world, asks the pure packages what to do, and does it.
- **One binary package**, `cmd/main`, `pkgtype(kind: "executable")`: parse, `Request`, the transport, `Answer`, print, exit code. moon names the executable after its directory, so the tool's name is given where the binary is installed.

#### Pure and effect

- A package is pure or it is not: no package is mostly pure. When a change would put I/O in a pure package, the effect package reads it and passes what it read in as an argument.
- A table is an enum, each fact a variant: a variant left out of a `match` fails `moon check --deny-warn` (`partial_match`), so no fact goes missing silently.
- A bound is a type whose only constructor checks it (a key's length, a value's size, a version from 1): a struct whose fields are private to its package. Every later function takes the type, so nothing out of bounds gets past the edge.
- When a format is small (a file format, a number kind), own its reader in a pure package rather than depend on a library `moon prove` cannot check, and record why in a decision. Refuse past a fixed width (`too_large`) rather than add a big-number dependency or wrap.
- A reader the effect package feeds a chunk at a time lets it choose: whole below a threshold, streamed above, never the whole of stdin read before it decides.
- The answer is printed by the one writer of [the output contract](help:output), a broken pipe a quiet end.

#### Deep packages

- A pure package earns its place by depth: much deciding behind few functions, where its interface is all a caller must know, contracts, call order and refusals included.
- Run the deletion test: were the package gone, would every caller re-check what its contracts and types now carry? If not, it only passes through; fold it into its caller.
- When a package's shape is in question, design it twice: sketch two unlike interfaces (the fewest functions; the effect package's commonest call made one line) and keep the one whose contracts stay smallest while callers need nothing more.
- Read the `.mbti` diff that `moon info` writes after each change: a change there is a change to what the package offers.

#### Dependencies

Dependencies stay few: the toolchain's `moonbitlang/core` (its `argparse`, `json`, `env` and `async`), tide-cli's help package, and, for a tool that chose a capability, the library its topic names ([capabilities](help:capabilities)), each pinned to a version in `moon.mod`.

Reach other systems through their own CLIs, one function per command, the only place that builds its command line. No SDKs, no tokens handled. That function is a real seam, filled twice, by the command and by its stand-in on `PATH`, so it needs no trait: a trait with one implementation is indirection, not a seam.

### `tide-cli help prove`

Every public function of every pure package carries a contract that `moon prove` proves, wherever it can read the function's body.

A pure package opts in with `"proof-enabled": true` in its `moon.pkg`, and the gate runs `moon prove` ([gate](help:gate)). A tool that does not prove yet is moved onto it by a change of its own, never as a side effect of another.

#### What to prove

- Prove two kinds of rule: **bounds** (never negative, never past a limit) and **order** (this step only after that one; this step last). `moon prove` proves a function's `proof_require` and `proof_ensure` on integers, and its loops' invariants.
- A function without a contract is not checked, and neither is a call from one: a caller with no contract may pass what its callee's contract refuses, and the proof stays green. So every public function of a pure package carries a contract wherever `moon prove` can read its body.
- Know its edge. A contract proves what a call requires, not that the call happens: make the last step the only thing that can produce the return value.
- The proof starts at what the effect package reports, not at the world: contract what crosses into the pure package, and let the effect package refuse what does not fit.
- Lengths are out of its reach: `s.length()` or `a[0]` in a contracted body is refused (`unsupported primitive operator in logic body`). A bound on a text's or an array's length is a type whose only constructor checks it ([packages](help:packages)).
- What a contract cannot say, say with `@quickcheck`, its generator started at the edges random input rarely reaches, or a broken rule stays green.
- Write the contract before the body that meets it, and run `moon prove` to see it refuse the code as it stands, or a broken body (a limit one past, an empty value let through, swapped arms): a contract never seen to fail proves nothing new.
- Prove the tool's own decisions: a limit, a count, a transition, a refusal. A proof that nothing overflows proves little.

#### When a function does not prove

No exemptions. Never drop a contract to get past the prover, never move a function out of a pure package to escape the check, and never edit the gate to skip it.

- Read the failing goal: which contract, at which call.
- Strengthen the precondition the caller can prove, split the function so each part states what it needs, or change the type so the bad case cannot be built.
- Where the prover cannot read a construct (a chain of closures), write it plainly: a loop with its invariant.
- A goal past its time limit is split or re-stated, never given more time.

### `tide-cli help output`

Every command prints exactly one JSON object on stdout, or a stream command one per line, the last its answer: that is the output contract.

- A failure is `{"error": "…"}` and a non-zero exit. Warnings go to stderr.
- An expected outcome is an answer with exit 0, not an error.
- An error names every fault at once, each with the line that fixes it.
- A stream command prints one `{"event": …}` per line before its answer, and its exit code is derived from that last line ([streams](help:streams)).
- Any exception to these is named in the top-level help.
- tide-cli's `output` package is the one writer: `@output.answer(json)` prints the answer, `@output.refuse(message)` prints `{"error": …}` and exits 1, `@output.markdown(text)` prints help. A reader that closes early ends the tool quietly, nothing on stderr.

#### Refusals

- Every refusal is a variant of one enum in a pure package, its table of refusal codes: it implements the help package's `Table`, its `code` the snake_case code the tool prints, its `help` the variant's help, and the variant carries what its fix needs.
- The answer names the fix as a key, not inside prose: `{"error": "<summary>", "faults": [{"code", "message", "fix"}]}`. `doctor` answers `findings`, each `{"finding", "fix"}`.
- A refused command changes nothing.
- Collect every fault before answering; stop early only where past a fault nothing more can be known (a broken byte stream).
- A command whose job is to fail a hook (a `check`) may exit non-zero on its finding: give it its own exit code, distinct from refusals, keep the refusal's shape, and name it in the top-level help. Exit codes are constants, placed in help by a placeholder.
- The exit code, and for a served command the HTTP status, is derived from the refusal in the pure package, never chosen where it is printed ([handle](help:handle)).

### `tide-cli help compose`

A command's answer may become another command's input: a command that takes one reads it as that answer's own type, versioned, and refuses what it does not know.

- It takes the answer as one JSON object, from a file argument, `-` for stdin, so `a | b -` composes them. Its type is the producing command's answer type itself, from that tool's pure package: never a second schema of the same answer.
- An answer meant to be read by another program (on another machine, by another version) names its kind, `<tool>.<answer>`, and its format's version, beside its fields: `{"kind": "…", "version": <n>, …}`. The version is raised whenever a field is renamed, removed or changes meaning.
- The reader refuses an unknown kind, an unknown version and an unknown field, each with its code and fix (`bad_input`, `unknown_kind`, `unknown_version`, `unknown_field`), and never ignores one: the specification is generous, its reading strict. Its `FromJson` is written by hand and refuses a key it does not know.
- A key that names a thing the next command takes as an argument is named as that argument: an answer's `id` feeds `--id`, not `entry_id`.
- A tool reads another command's answer in one place, one function of its effect package; JSON parsed from stdin anywhere else is drift.

#### Another machine

A tool reaches no other machine itself: how bytes get to another machine is its caller's choice, not the tool's.

- A tool reads and writes the machine it runs on. Another machine is reached by its caller, through a pipe, `<tool> … | ssh <host> <tool> … -`, or through the tool's own `serve` and its HTTP transport ([serve](help:serve)).
- A tool never runs a remote shell or copy program: `ssh`, `scp`, `sftp`, `rsync` or the like. A tool whose job is to call a service's API over HTTP is not caught by this rule. Its tests drive what they like.

#### Flags

A flag's name means one thing in every tool, and a command does one job: an agent guesses what a flag does from its name, and each option doubles the cases to test.

- A new job is a new command, not a flag on an old one. A command takes at most 9 options of its own, its positional arguments, the global options it inherits and its field flags aside; past it, split the command.
- A command that writes a record takes a flag per field, made from the tool's one table of the record's fields: `provider add <name> --auth-url <URL> --port <PORT> …`. A field flag takes a value and sets that one field; it never chooses what the command does, so a switch, or a value that picks a mode (`--format`, `--mode`), is an option of its own.
- What a tool can detect is no flag: it reads the terminal, the file or the store itself rather than ask.
- `-` names stdin where a file is taken; `--` ends the options, so an argument after it is never read as one.
- The shared flags mean the same everywhere: `--dry-run`, which writes nothing and answers what the write would; `--db <PATH>`, global, the store, else `<NAME>_DB`, else the XDG data directory's; `--all`, every one, not only those the command answers without it. There is no `--json`: every answer is JSON already.

### `tide-cli help manual`

Help is the only manual, written with tide-cli's help package, where each fact's help is written on the type that is its one home.

A tool whose help is not on the help package yet (a usage string or a help text of its own) is moved onto it first, in a commit of its own, before the change that touches its help, and every existing command's and refusal code's text moved where its fact lives.

#### Where it lives

- Help is Markdown, written on the type that is each fact's one home: the enum of the tool's commands implements `Command`, each variant answering its `CommandHelp` (its name, its group, its text, its arguments); an enum of refusal codes implements `Table`; a topic is a `Topic`. `Help::new` assembles them, `.topic`, `.table` and `.constant` add the rest; nothing is copied by hand.
- The types list the facts. A fact left out is a failure, never a silent gap: a command or a refusal code whose variant has no arm in its `match` fails `moon check --deny-warn`, and a command without text fails `check`.
- The same description parses argv (`Help::parse`), so the help and the parser never disagree.
- The answer is the Markdown as written: no rendering, no wrapping, no width. Write each paragraph on one line.

#### What it answers

- `--help` answers the index: the tool's own text, then each command's line under its group, then each topic's line. `<command> --help` answers that command whole, `help <topic>` that topic, `help all` the whole manual; `-h` answers what `--help` does. What belongs to no command (how to sign in, the errors' shape, a concept every command shares) is a topic.
- A command's line in the index is the first line of its text; a topic's, the first sentence of its Markdown, so a topic opens with one. The tool's own text sends the reader to `<command> --help` before a command's first run.
- The manual says: what it is, what it needs, what to run first, the commands grouped by who runs them, the rules to know first, and every departure from the output contract.
- A command's help says: when to run it, what it reads and writes, what it answers (every key, with an example object), what it may refuse, what trips you up. Who runs it is its group, declared where it is defined.
- A command's or topic's help is written as a page of its own: its sections are `##` headings, the title left to the manual, which nests them under wherever it places that help.

#### What it never does

- A number, an exit code or a code list is written once, in code, and placed in help by a placeholder, its name in braces after `const:` for a constant (`Help::constant`), after `table:` for a table (`Help::table`). A message names a topic by `Help::reference`, never by its name written out.
- Help names nothing its reader cannot open: no decision record numbers, no repository paths, no internal documents. The reader has the binary and its help, nothing else.

#### Shipping it

- Every tool ships `skills/<tool>/SKILL.md`: a description of when to use it and a few lines that send the agent to `--help`, the index, nothing more.
- `@help.check(manual())` in a test is the one test that keeps the manual whole: every command has text and a group, every argument and refusal code has help, every placeholder and topic link names something, every topic opens with a sentence, none is named `all` and no two share a name. It names every fault at once.
- When a command changes, its help changes in the same commit.
- Test it as a stranger: from `--help` and the command's `--help` alone, could an agent that never saw the tool run it?

### `tide-cli help state`

The process holds nothing: the truth lives in the world (files, other CLIs, the tool's own database), and each request reads it again, never from memory.

- No daemon state, no cache that is the truth, no file only this tool understands. The one exception is the tool's own database, its schema declared in code and exported as JSON by a command ([database](help:database)).
- Every write is idempotent: run twice, same world.
- Kill it anywhere and the next run finishes the job from what it reads.

#### Writes

- A write is whole: to a temp file beside the target, flushed, renamed over it, so a kill leaves the old file or the new. A write to the tool's own database is one transaction instead.
- Writes that may run at once take an exclusive lock on a file of its own (the rename replaces the target's inode); a read needs none. Without a lock, the help says to run one at a time.
- Writing what is already there changes nothing, version included, and answers `"changed": false`.
- A write to the tool's own store that changed something appends its changes in its transaction, and a read answers the store's cursor, so a caller follows on from it ([database](help:database)).
- A write answers `changed` and takes `--dry-run`, which answers what the write would and writes nothing. It decides from its arguments alone, reading no credential or environment, so it runs and is tested without them; a write to the tool's own database decides from the store too. A tool that only reads needs no dry run.
- A write that changed something answers `undo` beside `changed`: the command lines, in order, that put the world back as it was, built in the pure package from what the write decided. A write that changed nothing answers no `undo`, and `--dry-run` answers the `undo` the write would. Each line is itself a write of the tool, under these same rules: idempotent, with `--dry-run`, answering its own `undo`. An agent that may not ask acts on a write it can take back ([beliefs](help:beliefs)); to make a delete undoable, keep what it deletes.
- An `undo` line never carries a secret value: a command line lands in argv and in its caller's logs. A write whose undo would restore one keeps what it replaces or deletes sealed, never in plaintext, and its line names that copy without its value (`<tool> restore <ref>`); a write that keeps no sealed copy is irreversible, as below.
- A write that cannot be undone (it sent something out, it deleted what it holds no copy of) says so in its help, and answers `"undo": null` with `irreversible` saying why; its `--dry-run` answers the same, so the caller knows before it runs.

### `tide-cli help handle`

A command is data: argv is parsed into a `Request`, one function `handle` answers it with an `Answer`, and the CLI only carries them.

- `Request` and `Answer` are enums in a pure package. The `Answer` is the JSON the command prints ([output](help:output)); a refusal is an `Answer` too.
- Every command runs through one function, `async fn handle(Request) -> Answer`, in the effect package: the package that reads the world, asks the pure packages, and acts.
- The binary is: parse (`Help::parse`), `Request`, a transport, `Answer`, print, exit code. The transport is in-process (a call to `handle`) or HTTP to a server's `handle` ([serve](help:serve)); nothing else differs.
- The HTTP API's bodies are `Request` and `Answer` themselves: there is no second schema of the API to keep in step.
- The exit code and the HTTP status are both derived from the refusal, in the pure package that holds the refusal codes, so a local run and a remote call answer the same: same JSON, same exit code.

#### Their JSON

`derive(ToJson)` writes an enum as `["Add",{"text":"hi","dry_run":false}]`, and its tagging options are deprecated, so `Request` and `Answer` implement `ToJson` and `FromJson` by hand, in the shape below, and a round-trip test holds each variant to it.

- A `Request` is one object, the command's name in snake case under `command` and its fields beside it. `doctor` is `{"command": "doctor"}`; `add` is `{"command": "add", "text": "…", "id": null, "dry_run": false}`.
- A command with verbs holds an enum of its own in one variant, its verb under `verb` in the same object: `{"command": "session", "verb": "refresh", "refresh": "<token>"}`. The key is `verb` whatever the tool calls its verbs. Fields common to every verb are kept once, beside the verb, in the same object.
- An `Answer` prints its fields alone, `{"findings": […]}` for `doctor`, with no tag naming it. Its `FromJson` reads the first variant whose fields fit, so a variant whose JSON another would also read goes ahead of that other.
- A refusal is the variant `Refused`, `{"error": "<summary>", "faults": [{"code", "message", "fix"}]}` ([output](help:output)), each `code` a refusal's code in snake case, `"usage"`.

#### Which machine it reads

- `handle` reads only the machine it runs on. Run locally, that is the caller's; served, the server's.
- A command that needs the caller's machine (its files, its CLIs, its environment) has the client read it and put what it read in the `Request`, as the effect package passes what it read to a pure package. `handle` then decides from the `Request`, wherever it runs.
- Each command's help says which side it reads: the caller's machine, through the `Request`, or the machine `handle` runs on.

### `tide-cli help capabilities`

Every tool has the core; a database, a server, jobs, streams, sessions, operators and support are capabilities it chooses, and a tool that does not need one does not take it.

- **The core**, in every tool: the pure packages, `handle` ([handle](help:handle)), the help, the gate, the fits (slimfit, truefit, docfit).
- **The capabilities**: `db` ([database](help:database)), `postgres`, the same store on Postgres for many servers sharing one database ([database](help:database)), `serve` ([serve](help:serve)), `jobs` ([jobs](help:jobs)), `stream` ([streams](help:streams)), `session` ([sessions](help:sessions)), `operators` ([operators](help:operators)), `support` ([support](help:support)). A tool has one store, `db` or `postgres`, never both. `jobs` needs a store; `session` and `operators` need a store and `serve`; `support` needs a store, `serve`, `session` and `operators`.
- The rules of the database, HTTP and listening hold only for a tool with a store or `serve`; a core tool has none of them.
- A tool records its choice in a file at its root, so what it chose is read, never guessed.

#### The libraries

On MoonBit's native target each capability rests on one library, pinned in the tool's `moon.mod`:

- `db`: `moonbitstack/moonsqlite@0.4.3`, SQLite vendored, so no host library is needed.
- `postgres`: `moonbit-community/postgres@0.1.4`, a pure MoonBit async client and pool.
- `serve`: `moonbitlang/async@0.22.11`, its `http` server and client.
- `jobs`: a row in the store, its runner a process of `moonbitlang/async`'s `process`.
- `stream`: one JSON line per event over `moonbitlang/async`'s HTTP and stdout.
- `session`, `operators`, `support`: deferred until their signing library is tried.

That runtime is async throughout: `handle` is an `async fn`, the binary's `main` too.

#### The runtime

What every tool would otherwise write again (opening and migrating the store, the HTTP transport and server, the job runner, the stream) belongs in one runtime, kept in tide-cli, which a tool depends on pinned to a version, with only the capabilities it chose. tide-cli has no runtime yet: until it does, a tool that needs a capability builds it on the library above, in its effect package, by the rules of its topic.

A tool's repository holds only its own code: its `Request` and `Answer`, its `handle`, its list of migrations, its commands. Once the runtime exists, never a copy of it: code copied into each tool and edited there cannot be brought back to one home.

### `tide-cli help database`

A tool with `db` keeps its own data in one SQLite database that belongs to `handle`, not to a server, so a local run and a served one read and write the same way.

A tool chooses one store when it is built: `db`, SQLite, for a tool whose data lives on the machine it runs on; `postgres`, below, for a tool that runs as many `serve` processes reading and writing the same data at once. Its migration steps are written in one SQL dialect, so a tool has one store, never both.

- SQLite through `moonbitstack/moonsqlite`, which vendors it, at the one version the tool pins; the journal in WAL mode.
- A write is one transaction: the database's data is never written by temp file and rename ([state](help:state)), and a kill leaves the transaction whole or not begun.
- A write that reads first takes the write lock first: its transaction is `BEGIN IMMEDIATE`. A deferred one reads under a shared lock, and when another write commits before it writes, SQLite refuses it `database is locked` at once, whatever the busy timeout, since what it read is stale.
- The default path is in the XDG data directory, `$XDG_DATA_HOME/<name>/<name>.db` (`~/.local/share` when unset); `--db <path>` or the environment variable `<NAME>_DB` overrides it.
- `handle` reads it again on each request, holding nothing between them.
- A write's `--dry-run` ([state](help:state)) runs the write's own transaction, its reads and its decision, and rolls it back: it answers as the write would, from what the store holds, and reads no credential, no network, no environment but what finds the store.

#### Migrations

- Opening the database migrates it, idempotently. Its version is SQLite's `user_version`; the steps are an ordered list in a pure package, step `n` taking the store from version `n - 1` to `n`, each step and its `user_version` written in one transaction. Processes that open it at once each wait their turn, so it is made and migrated once.
- A store at a version newer than the binary knows is refused: `store_newer`, its fix to upgrade the tool. It is never written by an older binary.
- Steps are only appended: a released step is never edited, since stores already past it will not run it again.

#### Changes

- A write that changed something appends, in its own transaction, one row per thing it changed to a table `changes`: `{cursor, at, kind, id, from, to}`, `from` and `to` its JSON before and after, `null` for one created or deleted. A write that changed nothing and a `--dry-run` append nothing.
- The cursor is opaque: a string the tool hands out and takes back, which a caller never compares or parses.
- A read answers the store's cursor beside its data, read in the same transaction. A caller reads once whole, then `<name> changes --since <cursor>`, missing no change and seeing none twice; `--follow` makes it a stream ([streams](help:streams)).
- Changes are kept for a retention the store's config holds; a write prunes those older as it appends, and a `--since` older than what is kept is refused `cursor_expired`, its fix to read the store whole again.

#### Export

The schema is declared in code, and a `db` command answers the whole store as JSON (`<name> db export`), so the database is never a file only this tool understands.

#### Postgres

`postgres` is the same store on Postgres, through `moonbit-community/postgres`, each rule above held the Postgres way.

- `--db <URL>` or `<NAME>_DB` is its connection string; it has no default, and with neither it is refused `no_store_url`.
- Its version is the one row of a table `store_version`; each migration step takes a transaction-scoped advisory lock (`pg_advisory_xact_lock`) and reads the version again, so servers that open it at once migrate it once.
- A write that reads first locks what it decides from before it reads: `SELECT … FOR UPDATE` for rows that exist, `LOCK TABLE … IN SHARE ROW EXCLUSIVE MODE` when it decides from rows that may not.
- Its tests run on a throwaway cluster of their own, `initdb` into a temp directory and `pg_ctl` on a unix socket there, stopped and removed when the test ends: no container, no account, no server shared between tests.

### `tide-cli help serve`

A tool with `serve` answers its `handle` over HTTP too, so a client on another machine runs the same commands with the same answers.

#### Builds

- One binary of the tool's one name holds it all: `handle` in the process, `<name> serve`, and the client, chosen by `--server <url>` or the environment variable `<NAME>_SERVER`. With neither, it calls `handle` in the process.

#### HTTP

- HTTP/1.1 and JSON, served and called with `moonbitlang/async`'s `http`. Each command has one path, derived from the manual's commands: `POST /<command>/<subcommand>`. The request body is the `Request`, the response body the `Answer`, and the status is derived from the refusal as the exit code is ([handle](help:handle)).
- The body is the tool's whole `Request` as its `ToJson` writes it, not the subcommand's arguments alone. A `--dry-run` left out is false.
- The path routes and authenticates; the body alone says which command `handle` runs. An unknown path is refused `unknown_path` (404), a body that is not a `Request` `bad_request` (400). A caller of an open path is anyone, whatever its body names, so `handle` decides from the caller's identity, never from the path it was sent to.
- `<name> help api`, made from the same help, lists every path with its command's line, derived each time it is asked for: never a second home of the API.

#### Files

- A command that takes a file, such as a photo, has a file parameter. Locally it is a path, `--photo <path>`; over HTTP the body is `multipart/form-data`, the part `request` the `Request` as JSON, in which the file is the name of its part, and a part of that name holding the file.
- The tool declares how large a file may be once, a constant of its core; a larger file is refused `too_large` (413), locally before it is read, served as soon as the server has read past the limit.
- A stream or a job takes no file.

#### Listening

- `serve` listens on `127.0.0.1` by default, without auth, and refuses any other address without an authenticator (`not_loopback`).
- A tool serves another machine only with an authenticator, and only once its own decision record decides its auth: how a caller logs in, and how its credential is issued and kept.

#### Auth

- The tool's core defines its caller's identity, an enum of its own (`Anyone`, `Operator`, `User(id)`), and `handle` takes it beside the `Request`. Whether a caller may do a command is `handle`'s to answer, from it.
- The authenticator reads the request's headers and answers the identity or a refusal, `no_credential`, `bad_credential` or `credential_expired` (401), or `forbidden` (403). The paths any caller may call (a health check, the login itself) are listed as open, never authenticated.
- A command run in the process, with no HTTP, has no request to authenticate: the tool passes `handle` the identity its help names for a local run.

#### Behind a load balancer

- HTTPS ends at the load balancer: `serve` speaks plain HTTP. Its data is in the Postgres store ([database](help:database)), each process stateless.
- The client's address is read from `X-Forwarded-For` only for a request from a proxy the tool names as trusted; otherwise it is the peer.
- `GET /healthz` answers 200 `{"live": true}` while the process serves; `GET /readyz` answers 200 `{"ready": true}` while it is not draining, else `not_ready` (503). Neither is authenticated.
- Sent SIGTERM, the server takes no new connection, answers `/readyz` `not_ready`, and ends once every request it is answering is answered, within a bound under what its container is given to stop.
- Each request has an id, its `X-Request-Id` or one made up, which the answer carries back; every request is one JSON line on stderr, `{"request_id", "client", "method", "path", "status", "ms"}`.

### `tide-cli help jobs`

A tool with `jobs` runs a long command as a job: a row of its database, run by a process of its own, answered at once and followed later.

- Each command declares itself quick or a job, in its pure package; its help says which.
- A job command answers at once `{"job": "<id>", "status": "queued"}` with exit 0. With `--wait` it waits and answers the job's final `Answer`; `--timeout <seconds>` bounds the wait, and a timeout answers the job's state, `"timed_out": true`, under an exit code of its own.
- A job is a row of the tool's database, run by `<name> job run <id>` in its own process, spawned detached with `moonbitlang/async`'s `process` by the CLI or by `serve`, with the same code.
- Its subcommands: `job list`, `show`, `wait`, `follow`, `cancel`, `resume`. `run` is the binary's own, never sent to a server. `follow` is a stream ([streams](help:streams)): the job's events, kept in the database as its command emits them, then its answer.

#### Lost and resumed

- The runner beats a lease in the job's row. A job past its lease is lost, and any command that reads it answers so: none has to be running to notice.
- A job is written in idempotent steps, each checkpointed in the database, so the runner that takes a lost job on continues from the last one done.
- A runner takes the job it was spawned for, else the oldest job queued or lost; `job resume <id>` queues a lost job again and spawns its runner at once.
- A step that cannot be repeated (a payment, a message sent) fails the job if it was lost there, with the fix: run it again.
- `serve` resumes its own lost jobs when it starts.

#### How many run

- At most N jobs run at once: by default half the cores, set by a flag or `<NAME>_JOBS` and kept in the database's config. The rest queue.
- Each runner, as it ends, takes the next queued job. There is no daemon: the queue is the database, and the runners are processes.

### `tide-cli help streams`

A tool with `stream` has commands whose output is a stream: one JSON event per line, the last line its answer.

- Each command declares itself a stream or not; its help says which.
- A stream command's stdout is NDJSON: one `{"event": …}` per line, then its `Answer` as the last line. The exit code is derived from that last line, as any command's is from its answer ([output](help:output)).
- Its `handle` also takes a reader and an event sink. Locally the reader is stdin and the sink is stdout. The reader is fed a chunk at a time, so a stdin of any length streams through in bounded memory.
- An event that cannot be written, its reader gone (`| head -1`, a client that left), refuses `closed`: the command stops there and the process ends quietly, nothing on stderr.
- Remotely, the client sends a chunked request body, the `Request` as its first line and then stdin as it is read, and the server answers a chunked body, status 200, each line as it is emitted: both NDJSON, the answer byte for byte what the CLI prints locally. Both bodies flow at once, over `moonbitlang/async`'s HTTP.
- `<name> help api` marks each stream's path.
- `job follow` streams a job's events by reading them from the database ([jobs](help:jobs)), and `changes --follow` the store's changes as their writes commit ([database](help:database)).
- No SSE, no WebSocket. A browser client, once one exists, gets an SSE encoding derived from the same events.

### `tide-cli help sessions`

A tool with `session` keeps its users' sessions: its login issues a short access token and a refresh token, any of its servers verifies the access token, and the refresh token is traded once for the next pair.

It is deferred: built once its signing library has been tried. It needs a store and `serve`.

- How a user proves who they are is the tool's own login command, decided in its own decision record on auth. Once it has verified the user, it issues a session and answers `{"user", "access", "access_expires", "refresh", "refresh_expires"}`, times in milliseconds since the epoch.
- The access token is signed and short-lived; the refresh token is random bytes, and the store keeps only its hash, never the token.
- `session refresh --refresh <token>` trades the token for a new pair, marking it used. The token used again is a stolen copy: it is refused `refresh_reused`, and its whole chain is ended, so its user logs in again.
- `session logout --refresh <token>` ends the session's chain; `session revoke --user <id>` ends every session of the user and refuses every access token issued to them up to now, on every server sharing the store. Both take `--dry-run` and are irreversible ([state](help:state)).
- A missing token is refused `no_credential`, an expired one `credential_expired`, and a forged or revoked one `bad_credential`, each 401.
- The signing keys come from the environment, `<NAME>_SESSION_KEYS`, out of the tool's secrets: the first key signs and every key verifies, so a key is rotated by putting the new one first.

### `tide-cli help operators`

A tool with `operators` is run by its operators, the people of its back office and the AI they drive, through its client: each holds a credential of their own with a role, each command declares the role it needs, every write is a row of an audit only ever appended to, and an irreversible command answers its plan before it runs.

It is deferred: built once its signing library has been tried. It needs a store and `serve` ([serve](help:serve)).

- `operator issue --operator <name> --role <role>` issues one person a credential, shown once; the store keeps only its hash. `operator revoke` ends every credential of a person, `operator list` lists them, never a token.
- The roles are ordered, least first, each admitting every command the roles before it admit. Each command declares the least role that may call it, in one exhaustive `match` over the tool's `Request`, and a caller below it is refused `role_needed` (403) before `handle` runs.
- Every call of a write, answered or refused, is one row of an audit table that refuses every update and delete. A request carries no secret, since its row keeps it whole.
- Without `--confirm`, an irreversible command answers its plan, `{"plan", "plan_id", "plan_expires", "confirm", "changed": false}`, and changes nothing; with `--confirm <plan-id>` beside the same arguments it runs only if the same operator, command, request and plan still hold, once. Otherwise it is refused, `no_plan`, `plan_used`, `plan_expired` or `plan_changed`, and nothing runs.
- Every field of an answer that holds personal information is marked in the tool's code and masked unless revealed: `--reveal` sends the fields whole to a role that may see them, and the call is a row of the audit.

### `tide-cli help support`

A tool with `support` answers its users: a user sends feedback from the app, which opens a ticket; the operators read, reply to and close tickets; a reply lands in the user's inbox, and the tool pushes it to their devices.

It is deferred: built once its signing library has been tried. It needs a store, `serve`, `session`, whose users send feedback and own an inbox ([sessions](help:sessions)), and `operators`, who answer ([operators](help:operators)).

- Its verbs, each `POST /support/<verb>`: `feedback`, `inbox` and `read`, a user's; `tickets`, `show` and `attachment`, an operator's to read; `reply`, an operator's and irreversible, planned before it is confirmed; `close`, an operator's.
- A ticket is `open` until support replies, `answered` once it has, and `closed` once `close` closed it. Feedback is never withdrawn, and a ticket never opened again.
- The inbox and its unread state are the backend's, so every device of the user reads the same; the tool's own system messages sit beside support's replies.
- The text of feedback and of a reply is bounded, and so are the screenshots and the diagnostics file, by limits of the tool's core that may lower the runtime's, never raise them.
- A confirmed reply queues its push inside the reply's transaction, so a push is queued if and only if its reply is; the tool sends what it queued after the commit.
- What the user gave is personal ([operators](help:operators)): an operator reads it masked unless revealed. What support wrote is never masked.

### `tide-cli help alignment`

A tool is kept aligned with these rules by tide-cli itself: it reads a tool's repository and answers how it has drifted, each drift with its fix.

tide-cli does not read a tool yet: `doctor`, `next`, `upgrade` and `add` are built after this manual. Until then the gate, the fits and the tool's tests hold what they can, and a tool is checked against this manual by hand. What they will hold:

- `tide-cli doctor` reads any tool's repository and answers its drift from the current rules, each finding with its rule and its fix, a newer agent-cli commit than the one tide-cli pins among them, and a public function of a pure package that `moon prove` can read and has no contract.
- A deliberate departure is declared in the tool's own file at its root, with the rule it departs from and the decision record that decides it, which must exist. A declared departure is no drift. One only written in a decision record's prose is drift: prose cannot be checked.
- `tide-cli next --all` answers the same drift as tasks, in the form factorium's idle runs file. tide-cli never files an issue itself.
- Each file `tide-cli new` writes is headed `generated by tide-cli, do not edit`, with the hash of what it holds. While it holds that, it is tide-cli's, and `upgrade` rewrites it whole; to make it the tool's own, delete the line.

### `tide-cli help every-tool`

Every tool has a `doctor`, a command that changes nothing, and a stamped `--version`.

- `doctor`: reads everything, changes nothing, names the fix of each finding.
- A command that says what would happen and changes nothing.
- `--version` stamped by a pre-build of the binary's package, which writes the version from `moon.mod` and `git rev-parse` into a generated `.mbt`: `1.2.3` for a release, otherwise `1.2.3+<commits>.g<commit>[.dirty]`.

### `tide-cli help tests`

A tool is tested by running its real binary against stand-ins for the CLIs it runs.

Test on every change, and before anything else when something is reported broken: then the diagnosis loop comes first ([diagnose](help:diagnose)).

#### Where tests go

- `moon test --target native` runs them: a blackbox test of a package's public functions in a `_test.mbt` file, a whitebox test in a `_wbtest.mbt` file.
- A test crosses the seam a caller crosses: a pure package's public functions, or the binary's arguments, stdout and exit code. One that reaches a private part, or breaks on a refactor that kept behaviour, tests past the interface: move it to the seam.
- Run the real binary, the one `moon build --target native` builds, with `@process.run` in an `async test`; assert its JSON and its exit code.
- An expected value comes from outside the code: a literal worked by hand, the spec's example, the other CLI's real output. Prefer `assert_eq` for a stable result; an `inspect` snapshot is refreshed by `moon test --update`, so read its diff as you would code. A `@quickcheck` property states a property (a round trip, an order, a bound); one that recomputes the answer the code's way passes by construction.
- A refusal has a test asserting its fix; a write, one that runs it twice, one that kills it midway, and, where it locks, one of many processes at once.
- With `serve`, the binary's tests run in the process and against one server on one store: no test counts on a store of its own, it writes values no other test writes, and reads back the ids it was answered.
- Where the tool can check something of its own repo (its README, its skill), a test checks it there.

#### Stand-ins

- Stand in for each external CLI with a program placed first on `PATH`: a script, or a package of the module built as an executable. Its state is one JSON file; it records calls and injects failures.
- Stand-ins and real code share the same constants.
- That stand-in, a temp directory (`@fs.tmpdir`), and the clock and seed passed in are the only fakes; a package of your own runs as it is.
- A stand-in is as awkward as the real system where the tool depends on it: unique ids, pages, an order its docs do not promise. What the tool relies on (an order, a filter) it does itself in a pure package, and the stand-in serves out of order to prove it.
- A stand-in for a metered system carries a table of what each call costs, measured on the real system, in one place the tests and the docs both read, and each command's test asserts what it spent beside the calls it made.

#### Fixtures

- A fixture git repo inside the source tree finds the enclosing repo and the user's config: its test sets `GIT_CEILING_DIRECTORIES` to the fixture's parent, `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`.

#### Red, green, refactor

- One behaviour per cycle, a tracer bullet: one failing test at one seam, the least code that passes it, then the next. Tests written all ahead test a shape you imagined.
- Red is seen, not assumed: run it and read it fail on its own assertion, not on a compile error or a missing stand-in. Where the test or check already exists, break the code or its input once and watch that one go red, naming what you broke. In a pure package the red may be a contract `moon prove` refuses ([prove](help:prove)).
- Refactor only on green, with the tests as they are; the gate runs after.

### `tide-cli help diagnose`

When a tool is reported broken, build the loop before any theory: one command that goes red on the symptom.

- First one command, already run, that goes red on the symptom as reported (its JSON key, its exit code, a stand-in's recorded call), the same each run, in seconds, unattended: a failing test, the binary on a fixture input, a `@quickcheck` property, or `git bisect run` when it once worked. Reading source for a cause before that command exists is the failure the loop prevents.
- A failure that comes and goes: pin the clock and seed passed in, loop it, run it in parallel, until it goes red often enough to chase. With no loop after trying, say so, naming what you tried.
- Minimise: cut the input, the flags and the stand-in's state one at a time, rerunning the loop after each cut, until every part left is needed for red.
- Rank three to five causes, each with what it predicts, and test them in order, one change at a time. A probe writes to stderr under one tag, never to stdout, whose one JSON object it would break.
- The minimised repro becomes the regression test at the seam where the bug happens, red before the fix and green after; then the first loop runs again. Where no seam reaches it, that is the finding: the change says so, never a test faked nearby.
- Done when the first loop is green, the regression test is in, a search for the probe's tag finds nothing, and the change names the cause found.

### `tide-cli help gate`

One `gate.sh` is the definition of "may land", the same wherever it runs.

It runs the moon at `$HOME/.moon/bin`, and fails unless `moon version` prints what `.moon-version` pins: moving the toolchain is a change of its own. Then, all for the native target: `moon fmt --check`, `moon check --deny-warn`, `moon prove`, `moon test`, and a release build, `moon build --release`; then the fits: `docfit check`, `truefit contract`, and, once slimfit has a MoonBit preset, `slimfit check`. It trusts nobody's `PATH` but the toolchain's.

- A warning is an error: `--deny-warn` is what makes a table's missing variant ([packages](help:packages)) fail.
- `moon prove` runs alone, before the tests: beside them it shares the cores, and its time measures them.
- The last step of a change, before the gate: `moon info && moon fmt`, then read the `.mbti` diff.

### `tide-cli help words`

Terms go in `GLOSSARY.md` and decisions in `docs/adr/`: see the skill `domain-modeling`.

Module and interface comments: see the skill `comments-first`.

### `tide-cli help checklist`

Check each of these before a tool ships.

- [ ] No pure package does I/O; each public function of one carries a contract `moon prove` proves, wherever it can read the body
- [ ] Each pure package proves the tool's own decisions, each contract seen to refuse a broken body ([prove](help:prove))
- [ ] One JSON object per command; failure is `{"error"}` and non-zero
- [ ] An agent that never saw the tool runs its first command from `--help` and that command's `--help` alone
- [ ] `@help.check` passes in a test, and help names nothing the reader cannot open
- [ ] Every error carries the line that fixes it
- [ ] Killing it mid-run and running it again loses nothing
- [ ] Running a write's `undo` restores the world as it was before the write, and no `undo` line carries a secret value
- [ ] Every command is a `Request` answered by `handle`, its JSON held by a round-trip test; run locally and through `serve`, it answers the same JSON and exit code
- [ ] Each command's help says which machine it reads, and, with `jobs` or `stream`, whether it is a job or a stream
- [ ] `moon check --deny-warn` is clean: every table's `match` is whole
