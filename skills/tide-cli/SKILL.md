---
# Generated from `tide-cli help all`; never edit it by hand: change the help, then run `TIDE_CLI_SKILL=write moon test --target native rules`.
name: tide-cli
description: Use when a task builds, designs, changes or fixes a CLI or command-line tool written in MoonBit (a repo with a `tide-cli.toml` holds one), be it a new tool, a new or changed subcommand, or its output, errors, help, `doctor`, tests, `gate.sh` or release. How every command-line tool (CLI) written in MoonBit is built here — read first by an AI agent, with pure packages proved by `moon prove`, a thin effect package, help as the only manual, answers in words on stdout and in JSON with `--json`, no state in the process. Load it together with any general design skill, since it fixes the structure those leave open.
---

# `tide-cli`

How every command-line tool (CLI) written in MoonBit is built here: read first by an AI agent, with pure packages proved by `moon prove`, a thin effect package, help as the only manual, answers in words on stdout and in JSON with `--json`, no state in the process.

An agent knows a tool by three things: its `--help`, its stdout, its exit code. Those are the interface, and every rule in this manual exists to make them trustworthy. Each topic below is one part of the rules: run `tide-cli help <topic>` for one, or `tide-cli help all` for every one, in the order to read them, before you design or change a tool. Run `tide-cli help --help` first.

`tide-cli` answers in words on stdout, to be read as they are, and with `--json` in one JSON object, for a program ([the output contract](help:output)). Each command's page gives its answer as that object, whose fields its words hold too: a line `<key>: <value>` each. A refusal is an `error:` and a `fix:` line for each fault, with `--json` `{"error": "…", "faults": […]}`, and exit 1 either way. Its help is Markdown, whatever the flag. Its skill is this whole manual, not a few lines sending the agent here, so an agent without the tool installed still has every rule.

This tide-cli writes skeleton 55: what `new` makes a tool from and `upgrade` brings one to. Which skeleton a tool is on, and what lies between: [alignment](help:alignment).

The rules are agent-cli's, the same rules for a tool written in Rust: a topic is agent-cli's rules in words that name no language, then their form in MoonBit, under `In MoonBit`; where agent-cli's words hold what a MoonBit tool does otherwise, the topic is its MoonBit form alone. A tool is released by tide-cli's own `packaging/release.sh`, which its `[cut]` runs ([release](help:release)). Which tool left an entry in `~/.cache/<tool>-scratch`, `$TMPDIR` or `/tmp` (`tide-cli-new.…`, `x-db.…`) its name says: [gate](help:gate).

## Usage

```
tide-cli [OPTIONS] <COMMAND>
```

## Arguments

- `--json`: Answer the command's one JSON object, for a program to parse, in place of words.

## Commands

Each command takes the arguments of `tide-cli` above too; they are not repeated under it.

### Run by the agent

#### `tide-cli new`

Writes a new tool's skeleton: a moon module whose `./gate.sh` is green as written.

Run it once per tool, before any of its code. It reads whether `--dir` exists and what it holds, and writes there: `core`, a pure package `moon prove` checks, holding the `Request`, the `Answer`, an exit code bounded by its constructor and the refusal codes; `service`, holding `handle`; `cmd/main`, the binary, with one command, `doctor`, and a `--version` that a pre-build stamps from `moon.mod` and git, its help on tide-cli's help package, and a test of the real binary; `help`, `output`, `packaging/release.sh` and `.github/workflows/release.yml`, tide-cli's own, copied as they are; and `gate.sh`, as [gate](help:gate) says. Each of these is headed by one comment line, `tide-cli skeleton <version>, <hash>: tide-cli upgrade rewrites this file while the hash matches the rest of it; delete this line to keep your edits.`, in the file's comment (`//` or `#`): the skeleton's version and the hash of what it holds, for `upgrade` later; and tide-cli.toml, unheaded, records the tool's name and the skeleton, 55, that `upgrade` and `add` read.

It also writes seeds, the tool's own from the start, never headed: `moon.mod`, its `description` the one `--description` gives (never a stock one: given none, it is left empty, which the release refuses, [release](help:release)), `.gitignore`, `factorium.toml` (`[gate]` running `./gate.sh` with docfit's baseline `regenerated`, `[idle]` running the fits' and `tide-cli next --all --json`, and `[cut]` releasing `sunfmin/tap/<name>`), `slimfit.toml`, `truefit.toml`, `README.md` and `skills/<name>/SKILL.md`, which sends an agent to `<name> --help`.

Then, in `--dir`, it runs `git init` (branch `main`), `. scripts/moon-path` (which finds, or downloads and installs, the toolchain its gate builds on), `slimfit init`, `docfit init` and `truefit check`, and stages every file, committing none. It takes no step outside the machine but that toolchain's download: no push, no repository, no factorium checkout. Run the tool's `./gate.sh` next, then add its commands by the pattern of `doctor`.

It answers `{"written": ["<dir>/moon.mod", …], "findings": [{"finding": "…", "fix": "…"}]}`: every file it wrote, and what the new tool still lacks, each with its fix: the README and the skill to fill in; the toolchain `scripts/moon-path` could not find or install (its gate builds on MoonBit's default channel's newest, [release](help:release)); and each program it ran that failed or is missing, with what to run by hand. With `--dry-run` it writes nothing and runs none of the programs, and answers the same but for what they would find.

It may refuse, naming every fault at once, writing nothing, and exiting 1 with `{"error": "…", "faults": [{"code": "…", "message": "…", "fix": "…"}]}` under `--json`, each code one of:

- `bad_name`: The name is not one a tool can have: lowercase ASCII letters, digits and single `-` between them, starting with a letter, at most 40 characters, since it names the module and the binary.
- `not_empty`: The target directory exists and holds something: `new` writes only into a directory that is missing or empty, so it never overwrites anything.
- `not_a_directory`: The target is a file, not a directory.
- `no_skeleton`: `upgrade` and `add` found no tide-cli.toml recording a `skeleton`: they rewrite only what `tide-cli new` wrote, and `tide-cli doctor` answers what a tool made by hand lacks.
- `newer_skeleton`: tide-cli.toml records a skeleton newer than this tide-cli's, 55: upgrade tide-cli first.
- `unknown_capability`: `add` names a capability tide-cli does not add yet: it adds `db`, `postgres`, `serve`, `stream`, `jobs`, `session`, `operators`, `support`, `converge`; the others come each with its own layer (ADR 0001).
- `one_store`: A tool has one store, `db` or `postgres`: `add` refuses what would give it the other (`jobs` brings `db`) and what needs the other (`session`, `operators` and `support` need `db`); its fix names what to add, in order, in a new tool, never the other store beside the one the tool has.
- `needs_capability`: `session` and `operators` need `db` and `serve`; `support` needs `db`, `serve`, `session` and `operators`, added first.
- `needs_integration`: With `--strict`: a file of the skeleton's that the tool keeps as its own (its header deleted, or edited under it) is written otherwise with the capability, and does not hold that change: integrate it by hand as the fault's fix says, or run `add` without `--strict`, which leaves the file and names it under `left` with `"integrate": true`.

##### Usage

```
tide-cli new [OPTIONS] <name>
```

##### Arguments

- `<name>`: The tool's name: its module's and its binary's, such as `plans`.
- `--dir <PATH>`: Where to write it, a directory that is missing or empty; `./<name>` when not given.
- `--description <TEXT>`: What the tool does for an agent, one English sentence: `moon.mod`'s `description`, the formula's `desc`, held by the release to the rules [release](help:release) gives. Not given, it is left empty, which the gate's release refuses.
- `--dry-run`: Writes nothing and runs nothing: decides as the command would, and answers what it would write.

#### `tide-cli upgrade`

Brings a tool `tide-cli new` made to this tide-cli's skeleton, 55.

It reads the tool's repository at `--dir`, `.` when not given, and its tide-cli.toml, which names the tool and the skeleton that made it. Each file of the skeleton (each file `new` heads, `packaging/release.sh` among them) that is missing, or still headed as the skeleton's (`tide-cli skeleton <version>, <hash>: …`, or the older `generated by tide-cli, …: skeleton <version>, <hash>`, both read) with the hash of what it holds but not as this skeleton writes it, its header among it, it rewrites whole as `tide-cli new` writes it now; then it raises tide-cli.toml's `skeleton` to this one's. A file whose header line the tool deleted is the tool's own, and one edited under its header is neither the skeleton's nor the tool's: it never writes either, and names each under `left`, with why and its fix, which shows how to write the skeleton's outside the repository and compare, never to delete the tool's file. A missing test of such a file (`scratch/scratch_wbtest.mbt` of `scratch/scratch.mbt`: `<file>_test.mbt` or `<file>_wbtest.mbt` beside `<file>.mbt`) it does not write either, as it may not compile against the tool's own, and names under `left`. A file left is no fault: the command still exits 0. It writes no seed (`moon.mod`, `factorium.toml`, `README.md`, …), nor slimfit's baseline, but one setting: to each MoonBit suite of `slimfit.toml` that sets no `setup` it adds `setup = ". scripts/moon-path"` with its comment, as the seed has them from skeleton 34, so slimfit builds on the gate's toolchain wherever it is started ([gate](help:gate)). To see what a seed says now, such as `[idle]` or the comments of `slimfit.toml`, run `tide-cli new <name> --dir <scratch>`, a directory outside the repository, compare the tool's seeds with those there, and take over by hand what changed. Each file is written beside itself, then moved over it, tide-cli.toml last, so a kill midway leaves a tool the next run finishes. Run again, it writes nothing more.

It answers `{"written": [{"path": "<dir>/gate.sh", "why": "…"}], "left": [{"path": "…", "why": "…", "fix": "…", "integrate": false}], "missing": [{"rule": "slimfit", "finding": "…", "fix": "…", "files": ["…"]}], "unchecked": ["…"], "callers": "…"}`, nothing written when the tool is current; `integrate` is `add`'s. `missing` is what it leaves undone of slimfit's setup, as `doctor` finds it, each with its fix; `unchecked`, why slimfit could not be read. `callers`, there only for a tool of a skeleton before 50, whose commands answered JSON alone, says what each program that parses the tool's stdout must do now: pass `--json` ([output](help:output)). With `--dry-run` it writes nothing and answers the same. It may refuse, writing nothing and exiting 1 with `{"error": "…", "faults": [{"code", "message", "fix"}]}`, the codes `no_skeleton`, `newer_skeleton` and `bad_name` of `tide-cli new`'s.

##### Usage

```
tide-cli upgrade [OPTIONS]
```

##### Arguments

- `--dir <PATH>`: The tool's repository; `.` when not given.
- `--dry-run`: Writes nothing: decides as the command would, and answers what it would write.

#### `tide-cli add`

Adds one capability to a tool `tide-cli new` made: what `upgrade` does, with the capability chosen too.

tide-cli adds `db`, `postgres`, `serve`, `stream`, `jobs`, `session`, `operators`, `support`, `converge`; others are refused `unknown_capability`, writing nothing, until their layer comes. What a capability brings, `add` adds with it: `jobs` brings `db` and `stream`. What it requires must be added first, or `add` refuses `needs_capability`: `session` and `operators` need `db` and `serve`; `support` needs `db`, `serve`, `session` and `operators`.

It records the capability in tide-cli.toml's `capabilities`, and writes the skeleton's files as they are with it: the capability's runtime, tide-cli's own package copied as it is with its tests, and its sections of `core`, `service` and `cmd/main`, each as its topic says, which [capabilities](help:capabilities) links. A capability brings those it needs when the tool has not chosen them. It also writes the capabilities' seeds where missing, for `db` `core/migrations.mbt`, the tool's own list of migration steps, for `converge` `core/conditions.mbt`, `service/conditions.mbt` and `service/conditions_wbtest.mbt`, the tool's own conditions with their effects and tests, and imports their modules in `moon.mod`, pinned as tide-cli pins them. Adding a capability the tool has is an upgrade.

A file of the tool's own that it leaves (`upgrade` says which) may be one the capability changes: the skeleton writes it otherwise with the capability than without, the entry `cmd/main/main.mbt` most often, and the tool's does not hold that change, so the tool may not build until it is integrated by hand. Such a file is under `left` with `"integrate": true`, in the answer of `--dry-run` as in the run's; its fix names the commands that write the skeleton without and with the capability, each in a directory outside the repository, the `diff` between the two files, and the checks to run after: carry the change into the tool's file, never delete it. One the capability leaves as it was, or that already holds the change (every line the change adds, none it takes away), is `"integrate": false`. Under `--strict`, for a run no one reads, it refuses each file to integrate as `needs_integration`, writing nothing, tide-cli.toml neither; a tool with none is added as without it.

It answers as `upgrade` does, and refuses every fault at once, each as the table of refusals says.

##### Usage

```
tide-cli add [OPTIONS] <capability>
```

##### Arguments

- `<capability>`: The capability: one of `db`, `postgres`, `serve`, `stream`, `jobs`, `session`, `operators`, `support`, `converge`.
- `--dir <PATH>`: The tool's repository; `.` when not given.
- `--dry-run`: Writes nothing: decides as the command would, and answers what it would write.
- `--strict`: Refuses `needs_integration`, writing nothing, where it would leave a file of the tool's own that needs integrating by hand: for a run no one reads.

#### `tide-cli doctor`

Answers how a MoonBit tool's repository has drifted from these rules, each finding with its fix.

It reads the repository at `--dir` (`.` when not given) and writes nothing: its `moon.mod`, `moon.pkg` files, sources, scripts, Markdown, `.moon-version`, `.agent-cli-rev`, `factorium.toml` and `truefit.toml`, past `.git`, `_build` and `.mooncakes`. A file headed `tide-cli skeleton <version>, <hash>: …` (or with the older header tide-cli wrote, which `upgrade` rewrites) is the skeleton's while the hash its header records holds; it is current when it is what this tide-cli's skeleton writes for the tool's name (its module's last part), whatever version its header names. In tide-cli's own repository (module `sunfmin/tide-cli`) it reads agent-cli's newest commit with `git ls-remote` (from `$TIDE_CLI_AGENT_CLI` when set) in place of holding `.agent-cli-rev` to this tide-cli's pin. A tool made by hand is read from the same files. Declared departures are not read yet ([alignment](help:alignment)).

It runs nothing of the tool's, but asks `slimfit doctor --repo <dir>` whether slimfit is set up, the judgement it reuses: its `no_config`, `bad_config` and `no_baseline` are `slimfit` findings, and the host's (`host_busy`, `tool_missing`, `no_target`) none. A fix takes back the last version git holds of `slimfit.toml` or `.slimfit/baseline.json` (the index, `HEAD`, or before the commit that deleted it, read with `git`); only one never recorded is written anew, the baseline by `slimfit init`, `slimfit.toml` as `tide-cli new` writes it. It rebuilds nothing itself. Where slimfit cannot answer (not installed, no git repository), `unchecked` says so.

A step of `gate.sh` and a `next` of `[idle] tasks` (those `tide-cli new` writes there) count when a command runs them: each line read as the shell's simple commands, comments and quotes taken off, a command running a step when its program (by its last path part) and subcommand begin it and the step's other words are among its own, other arguments allowed. A step only printed (`echo`, `printf`), only asked `--version`, or only asked its help (`--help` or `-h` after its subcommand, before any `--`) is a finding that says so; run elsewhere in the script, it counts. A step only handed to a wrapper it does not read (a variable as the program, `retry slimfit check`, `sh -c '…'`) is `unchecked`, naming how to verify it: run it with a stand-in first on PATH that records its arguments.

Where a fix shows the skeleton's file, it names the commands that write it in `<scratch>`, a directory outside the repository: `tide-cli new <name>`, then `tide-cli add` each capability tide-cli.toml records, in order, so a capability's file and a file its sections change are written as the tool has them. Where no record or no template says how the skeleton writes a file, it says so and names no command: a capability's file without a record of that capability, or a file of a template this skeleton no longer has.

It answers `{"findings": [{"rule": "…", "finding": "…", "fix": "…", "files": ["…"]}], "counts": {"<rule>": n}, "unchecked": ["…"]}`, exit 0 whatever it finds; `unchecked` names what it could not read or tell run, such as agent-cli's newest commit offline, slimfit unread, or a step behind a wrapper. Each rule is one of:

- `edited`: A file headed as tide-cli's skeleton was edited under its header: the hash its header records no longer holds, so it is neither the skeleton's nor the tool's own.
- `skeleton`: A file headed as the skeleton's, its hash holding, is not what this tide-cli's skeleton writes: an older skeleton (or an older copy of tide-cli's `help/` and `output/`) wrote it, or this skeleton writes no such file.
- `gate`: There is no `gate.sh`, the one definition of "may land".
- `gate_step`: `gate.sh` does not run one of the steps [gate](help:gate) names: it lacks it, or only prints it or asks its version or help.
- `tests`: `truefit.toml`'s `[promises] tests` runs `moon test` to list the tests, which `truefit check` runs: the suite again in every gate, and behind a pipe a suite that fails read as a shorter list. The skeleton's `scripts/test-names.sh` lists them from the sources ([gate](help:gate)).
- `slimfit`: slimfit is not set up as `slimfit doctor` judges it: no `slimfit.toml`, one it cannot read, or no `.slimfit/baseline.json`, so the gate's `slimfit check` refuses or holds nothing.
- `idle`: `factorium.toml`'s `[idle] tasks` does not run a `next` that `tide-cli new` writes there, a fit's or tide-cli's, so factorium files none of its tasks.
- `toolchain`: `gate.sh` or an `[idle]` not sourcing `scripts/moon-path`, which names the toolchain, or a `.moon-version` left pinning one nothing reads.
- `release`: No `packaging/release.sh`, no `[cut]` in `factorium.toml` or one whose step waits for the tap (`release.sh cut`, no `wait`), or `gate.sh` runs no `packaging/release.sh dry`.
- `doctor`: No source of the tool names a command `"doctor"`.
- `version`: The binary's `--version` is not stamped: its package has no pre-build writing the version, or no source answers `"--version"`.
- `help`: No package imports the help library (`<module>/help`): the help is not the manual.
- `output`: No package imports the output contract (`<module>/output`).
- `readme`: There is no `README.md`.
- `skill`: There is no `skills/<name>/SKILL.md`.
- `agent_cli_rev`: The tool's `.agent-cli-rev` names an agent-cli commit other than the one this tide-cli pins (ADR 0003).
- `agent_cli`: In tide-cli's own repository: agent-cli has a commit newer than the one `.agent-cli-rev` pins (ADR 0003).

##### Usage

```
tide-cli doctor [OPTIONS]
```

##### Arguments

- `--dir <PATH>`: The tool's repository; `.` when not given.

#### `tide-cli next`

Answers the drift `tide-cli doctor` finds as tasks, in the form factorium's idle work files.

It reads what `doctor` reads and writes nothing; tide-cli never files an issue itself. A task is one change that lands alone: one per rule, holding each of its findings. It answers `{"by": "tide-cli <version>", "task": {…} or null, "counts": {"drift-<rule>": n}, "next": "…"}`, the first task alone; with `--all`, `"tasks": […]` in place of `task`. A tool's `factorium.toml` runs `tide-cli next --all --json` in `[idle]`, since factorium parses it, after `tide-cli --version`. A task has `kind`, `drift-<rule>`, `summary`, `files`, `evidence` (its findings), `steps` (their fixes) and `accept`: met when `doctor` answers no finding of its rule on its files and no `unchecked` entry of that rule (each begins `<rule>: `), whatever another rule left unchecked and whatever its exit.

It answers the same scan `doctor` does. Where that scan is incomplete, as `doctor`'s `unchecked` names (agent-cli's newest commit unread in tide-cli's own repository, offline; slimfit unread; a step behind a wrapper), its `next` says what was not checked and why, beside any task: no task then is not "nothing to do". Its keys and exit 0 stay as ever, so factorium's idle runs read it as before. With `--strict`, an incomplete scan also adds `"unchecked": ["…"]`, each with why, and `"error": "…"`, and exits 2, apart from a refusal's 1; a complete one answers and exits as without it.

##### Usage

```
tide-cli next [OPTIONS]
```

##### Arguments

- `--dir <PATH>`: The tool's repository; `.` when not given.
- `--all`: Every task, not only the first: what factorium's idle runs read.
- `--strict`: Exits 2 with `error` where the scan is incomplete, for a caller that must tell a scan that found nothing from one that could not look.

#### `tide-cli moon`

Answers the toolchain a tool builds on now, found or installed as `scripts/moon-path` does, wherever it runs.

It runs the copy of `scripts/moon-path` this tide-cli carries, the one `tide-cli new` writes, so it needs no repository: a check outside a tool, such as an agent's role checking its toolchain, runs this rather than fetching the script. It asks MoonBit's default channel for its pair, uses `$HOME/.moon` where that prints it, else the side-by-side install, installing it when missing, as [release](help:release) says under "The toolchain"; it reads the same environment (`TIDE_CLI_MOONBIT_URL`, `TIDE_CLI_MOON_ROOT`, and a pair already held in `TIDE_CLI_MOON_HOME`, `TIDE_CLI_MOON`, `TIDE_CLI_MOONC`). It changes no shell's `PATH`: to build, source the tool's own `scripts/moon-path`.

It answers `{"moon": "moon <version> (…)", "moonc": "v<version> (…)", "home": "<MOON_HOME>"}`, what `moon version` and `moonc -v` print and the toolchain's home, as `release.sh moon` prints them inside a tool. When the channel cannot be read or the install fails it refuses, exit 1, `{"error": "…"}` holding what `scripts/moon-path` said, having changed nothing it did not make.

##### Usage

```
tide-cli moon [OPTIONS]
```

#### `tide-cli help`

Shows one topic of this manual, or all of it.

Run `tide-cli help all` before you design or change a tool: it prints every rule, in the order to read them. `tide-cli help <topic>` prints one, such as [the output contract](help:output). It reads nothing and writes nothing. It answers Markdown, with `--json` as without; a topic that does not exist is refused, naming those that do, with exit 1.

##### Usage

```
tide-cli help [OPTIONS] [topic]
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

A tool is one workspace: pure packages decide, one effect package acts, a thin binary carries the command to it.

- **Pure packages**, as many as the domain has parts. No I/O. Clock, environment and randomness arrive as arguments. None is published.
- **One effect package**, a library holding `handle(Request) -> Answer` ([handle](help:handle)). It reads the world, asks the pure packages what to do, and does it.
- **One binary package**: parse, `Request`, the transport, `Answer`, print, exit code ([serve](help:serve)).

#### Pure and effect

- A package is pure or it is not: no package is mostly pure. When a change would put I/O in a pure package, the effect package reads it and passes what it read in as an argument.
- A bound is a type whose only constructor checks it (a key's length, a value's size, a version from 1); every later function takes the type, so nothing out of bounds gets past the edge.
- When a format is small (a file format, a number kind), own its reader in a pure package rather than depend on a library the prover cannot check ([the prover](help:prove)), and record why in a decision. Refuse past a fixed width (`too_large`) rather than add a big-number dependency or wrap.
- A reader the effect package feeds a chunk at a time lets it choose: whole below a threshold, streamed above, never stdin read to its end at once.
- The answer is written so that a broken pipe is a quiet end: a reader may close early, and the tool neither crashes nor prints to stderr then.

#### Deep packages

- A pure package earns its place by depth: much deciding behind few functions, where its interface is all a caller must know, refinements, call order and refusals included.
- Run the deletion test: were the package gone, would every caller re-check what its refinements now carry? If not, it only passes through; fold it into its caller.
- When a package's shape is in question, design it twice: sketch two unlike interfaces (the fewest functions; the effect package's commonest call made one line) and keep the one whose refinements stay smallest while callers need nothing more.

#### Dependencies

Dependencies stay few: the argument parser, the help library, JSON, and, for a tool that chose a capability, the runtime with that capability alone ([capabilities](help:capabilities)).

Reach other systems through their own CLIs, one module per command, the only place that builds its command line. No SDKs, no tokens handled. That module is a real seam, filled twice, by the command and by its stand-in on `PATH`, so it needs no interface: an interface or generic with one filler is indirection, not a seam.

#### In MoonBit

- The workspace is one moon module, each package a directory with its `moon.pkg`. What the rules above call a refinement is a contract `moon prove` proves ([prove](help:prove)), or a type whose only constructor checks it: a struct whose fields are private to its package.
- A pure package imports nothing that reads or writes the world: not `moonbitlang/core/env`, nor `moonbitlang/core/async` and its packages.
- The effect package holds `async fn handle(Request) -> Answer`.
- The binary package is `cmd/main`, `pkgtype(kind: "executable")`. moon names the executable after its directory, so the tool's name is given where the binary is installed.
- A table is an enum, each fact a variant: a variant left out of a `match` fails `moon check --deny-warn` (`partial_match`), so no fact goes missing silently.
- The dependencies are the toolchain's `moonbitlang/core` (its `argparse`, `json`, `env` and `async`), tide-cli's help package, and, for a tool that chose a capability, the library its topic names, each pinned to a version in `moon.mod`.
- The one place that builds another CLI's command line is a function per command, with no trait.

### `tide-cli help prove`

Every public function of every pure package carries a contract that `moon prove` proves, wherever it can read the function's body.

A pure package opts in with `"proof-enabled": true` in its `moon.pkg`, and the gate runs `moon prove` ([gate](help:gate)). A tool that does not prove yet is moved onto it by a change of its own, never as a side effect of another.

#### What to prove

- Prove two kinds of rule: **bounds** (never negative, never past a limit) and **order** (this step only after that one; this step last). `moon prove` proves a function's `proof_require` and `proof_ensure` on integers, and its loops' invariants.
- A function without a contract is not checked, and neither is a call from one: a caller with no contract may pass what its callee's contract refuses, and the proof stays green.
- Know its edge. A contract proves what a call requires, not that the call happens: make the last step the only thing that can produce the return value.
- The proof starts at what the effect package reports, not at the world: contract what crosses into the pure package, and let the effect package refuse what does not fit.
- A text's or an `Array`'s length is out of its reach: `s.length()` or `a[0]` in a contracted body is refused (`unsupported primitive operator in logic body`). A `FixedArray`'s `length()` and `xs[i]` are read, under a `∀` too. A bound on a text's or an array's length is a type whose only constructor checks it ([packages](help:packages)).
- So are some field types: a struct's named field or an enum's payload holding an `Array`, `Map`, `Set`, `Json` or the package's own tuple struct fails the whole package, `unbound type symbol 'array'` (`'map'`, …); an `Array` passes only where the package also uses `FixedArray`. Write a `FixedArray` for an `Array`, a `FixedArray` of pairs for a `Map`, and `struct Name { text : String }` for `struct Name(String)`. A struct that must hold a `Map` itself is a tuple struct, `priv struct Index(Map[String, Int])`, in no field, payload or contracted body.
- What a contract cannot say, say with `@quickcheck`, its generator started at the edges random input rarely reaches, or a broken rule stays green.
- Write the contract before the body that meets it, and run `moon prove` to see it refuse the code as it stands, or a broken body (a limit one past, swapped arms): a contract never seen to fail proves nothing new.
- Prove the tool's own decisions: a limit, a count, a transition, a refusal. A proof that nothing overflows proves little.

#### When a function does not prove

No exemptions. Never drop a contract to get past the prover, never move a function out of a pure package to escape the check, and never edit the gate to skip it.

- Read the failing goal: which contract, at which call.
- Strengthen the precondition the caller can prove, split the function so each part states what it needs, or change the type so the bad case cannot be built.
- Where the prover cannot read a construct (a chain of closures), write it plainly: a loop with its invariant.
- A goal past its time limit is split or re-stated, never given more time.

### `tide-cli help output`

A command answers in words on stdout, made to be read as they are, or, with the global flag `--json`, in exactly one JSON object: that is the output contract.

- The first reader is an agent, and it reads stdout itself: words need no parser, no filter to guess, and no second command. `--json` is for a program. Whether stdout is a terminal decides nothing: an agent's is a pipe, as a program's is.
- A failure in words is an `error:` and a `fix:` line for each fault; with `--json`, `{"error": "…"}`. The exit code is the same either way, and non-zero. Warnings go to stderr.
- An expected outcome is an answer with exit 0, not an error.
- An error names every fault at once, each with the line that fixes it.
- What a program reads is JSON without the flag too, byte for byte the same with it: a stream command's lines, one `{"event": …}` each before its answer, its exit code derived from that last line ([streams](help:streams)); `changes`; `db export`; a refusal of any of them; and what `serve` sends over HTTP ([serve](help:serve)). The top-level help names them.
- Help is Markdown, with `--json` or without. Any other exception to these is named in the top-level help.

#### Words

- The words of an answer are made by a pure function in the tool's core, `Answer::words` in `core/words.mbt`, tested without the binary.
- A kind of `Answer` with no words of its own prints its fields, as the help package's `@help.words` writes any JSON: a line `<key>: <value>` each, a list an item per `- `, what a field holds indented under it, nothing as `none`. A new kind needs no arm to be readable. Give one its own where a sentence reads better, such as for an empty list (`no workers`).
- A text of several lines in an answer (a report, a screen) is printed as several lines, never as one with its `\n` escaped.
- Words leave out no field the reader needs next: an id, a cursor, an `undo` line. They are no format: a program that needs a field passes `--json`.

#### Refusals

- Every refusal is an entry of one table in a pure package, its table of refusal codes: one enum that implements the help package's `Table`, its `code` the snake_case code, its `help` the variant's help, the variant carrying what its fix needs.
- With `--json` the answer names the fix as a key, not inside prose: `{"error": "<summary>", "faults": [{"code", "message", "fix"}]}`. `doctor` answers `findings`, each `{"finding", "fix"}`.
- A refused command changes nothing.
- Collect every fault before answering; stop early only where past a fault nothing more can be known (a broken byte stream).
- A command whose job is to fail a hook (a `check`) may exit non-zero on its finding: give it its own exit code, distinct from refusals, keep the refusal's shape, and name it in the top-level help. Exit codes are constants, placed in help by a placeholder.
- The exit code, and for a served command the HTTP status, is derived from the refusal in the pure package, never chosen where it is printed ([handle](help:handle)).

#### Where it is decided

- `--json` is the help package's shared flag: every tool built on it takes `--json`, before the command or after, and `@help.check` refuses one declared by hand. `Help::json(argv)` says whether a run answers JSON: the flag is given, or its command is a stream (`stream=true` in its help) or one for a program (`json=true`, as `changes` and `db` are).
- `finish` in `cmd/main/main.mbt` is the one place that prints an answer. It asks `Help::json`, and prints the answer's JSON or its words.
- tide-cli's `output` package is the one writer: `@output.words(text)` prints words, `@output.answer(json)` the JSON object, `@output.markdown(text)` help. A reader that closes early ends the tool quietly, nothing on stderr.
- A test of the built binary passes `--json` where it parses, and one reads the words.

#### A tool made before skeleton 50

Its commands answered JSON alone. `tide-cli upgrade` gives it `--json` with the help package, whatever `cmd/main/main.mbt` it keeps, and says in its answer, under `callers`, that each program parsing the tool's stdout must now pass the flag. A tool that keeps its own `main.mbt` goes on answering JSON until its `finish` prints words: take `finish` and `printed` from the skeleton's.

### `tide-cli help compose`

A command's answer may become another command's input: a command that takes one reads it as that answer's own type, versioned, and refuses what it does not know.

- It takes the answer as one JSON object, from a file argument, `-` for stdin, so `a --json | b -` composes them. Its type is the producing command's answer type itself, from that tool's pure package: never a second schema of the same answer.
- An answer meant to be read by another program (on another machine, by another version) names its kind, `<tool>.<answer>`, and its format's version, beside its fields: `{"kind": "…", "version": <n>, …}`. The version is raised whenever a field is renamed, removed or changes meaning.
- The reader refuses an unknown kind, an unknown version and an unknown field, each with its code and fix, and never ignores one: the specification is generous, its reading strict.
- A key that names a thing the next command takes as an argument is named as that argument: an answer's `id` feeds `--id`, not `entry_id`.
- One function of the effect package is the one reader: it reads a type of the pure package that names its kind and version, by a `FromJson` written by hand that refuses a key it does not know, refusing with the codes `bad_input`, `unknown_kind`, `unknown_version` and `unknown_field`. JSON from stdin is parsed nowhere else. tide-cli's runtime has no such reader yet, and its `doctor` does not read this rule.

#### Another machine

A tool reaches no other machine itself: how bytes get to another machine is its caller's choice, not the tool's.

- A tool reads and writes the machine it runs on. Another machine is reached by its caller, through a pipe, `<tool> … --json | ssh <host> <tool> … -`, or through the tool's own `serve` and its HTTP transport ([serve](help:serve)).
- A tool never runs a remote shell or copy program: `ssh`, `scp`, `sftp`, `rsync` or the like. A tool whose job is to call a service's API over HTTP is not caught by this rule.
- tide-cli's `doctor` does not read this rule yet; a tool's tests drive what they like.

#### Flags

A flag's name means one thing in every tool, and a command does one job: an agent guesses what a flag does from its name, and each option doubles the cases to test.

- A new job is a new command, not a flag on an old one. A command takes at most 9 options of its own, its positional arguments, the global options it inherits and its field flags aside; past it, split the command.
- A command that writes a record takes a flag per field, made from the tool's one table of the record's fields: `provider add <name> --auth-url <URL> --port <PORT> …`. A field flag takes a value and sets that one field; it never chooses what the command does, so a switch, or a value that picks a mode (`--format`, `--mode`), is an option of its own.
- What a tool can detect is no flag: it reads the terminal, the file or the store itself rather than ask.
- `-` names stdin where a file is taken; `--` ends the options, so an argument after it is never read as one.
- The shared flags mean the same in every tool: `--json`, global, the one JSON object in place of words ([output](help:output)); `--dry-run`, which writes nothing and answers what the write would; `--db <PATH>`, global, the store, else `<NAME>_DB`, else the XDG data directory's; `--all`, every one, not only those the command answers without it. The help library gives every tool `--json`, and `@help.check` refuses one declared by hand; it has none of the others yet, so a tool declares them itself, as the skeleton does.
- The help library has no heading of fields yet, and its `check` does not count options.

### `tide-cli help manual`

Help is the only manual, written with the help library, which assembles it from where each fact lives.

A tool whose help is not on the help library yet (a hand-written text of its own on a command, or a help string) is moved onto it first, in a commit of its own, before the change that touches its help: the library pinned to a commit, and every existing command's and refusal code's text moved where its fact lives.

#### Where it lives

- Help is Markdown, written on the type that is each fact's one home: a subcommand's declaration, a refusal code's entry in its table, a topic's type. It is assembled when the tool is built; nothing is copied by hand.
- The types list the facts: the command tree and a table's entries, never a collection made at link time. A fact left out is a failure, never a silent gap: an entry without help does not compile, a command without text fails `check`.
- A test refuses a malformed command tree (a clashing flag, a duplicate name), which the argument parser otherwise refuses only when a run reaches it.
- The answer is the Markdown as written: no rendering, no wrapping, no width. Write each paragraph on one line.

#### What it answers

- `--help` answers the index: the tool's own text, then each command's line under its group, then each topic's line. `<command> --help` answers that command whole, `help <topic>` that topic, `help all` the whole manual; `-h` answers what `--help` does. What belongs to no command (how to sign in, the errors' shape, a concept every command shares) is a topic.
- A command's line in the index is the first line of its text; a topic's, the first sentence of its Markdown, so a topic opens with one. The tool's own text sends the reader to `<command> --help` before a command's first run.
- The manual says: what it is, what it needs, what to run first, the commands grouped by who runs them, the rules to know first, and every departure from the output contract.
- A command's help says: when to run it, what it reads and writes, what it answers (every key, with an example object), what it may refuse, what trips you up. Who runs it is its group, declared where it is defined.
- A command's or topic's help is written as a page of its own: its sections are `##` headings, the title left to the manual, which nests them under wherever it places that help.

#### What it never does

- A number, an exit code or a code list is written once, in code, and placed in help by a placeholder. A message names a topic by its topic reference, never by its name written out.
- The help library leaves a placeholder inside a constant's value as written: substitute it yourself, and a test asserts no help text holds `{const:`.
- Help names nothing its reader cannot open: no ADR numbers, no repository paths, no internal documents. The reader has the binary and its help, nothing else.

#### Shipping it

- Every tool ships `skills/<tool>/SKILL.md`: a description of when to use it and a few lines that send the agent to `--help`, the index, nothing more.
- The help library's `check` is the one test that keeps the manual whole: every command has text and a group, every placeholder and topic link names something, every topic opens with a sentence, none is named `all`, no shared flag is declared by hand, and no command takes more than 9 options of its own, its field flags aside ([compose](help:compose)).
- When a command changes, its help changes in the same commit.
- Test it as a stranger: from `--help` and the command's `--help` alone, could an agent that never saw the tool run it?

The whole `skills/<tool>/SKILL.md`, with `<tool>` the tool's name and the description the tool's own:

```markdown
---
name: <tool>
description: Use when a task needs `<tool>`. Say here what it is for, and when an agent should reach for it.
---

# <tool>

Run `<tool> --help` first: it is the manual, and its only copy. Run `<tool> <command> --help` before a command's first run, and `<tool> doctor` first on a new host.
```

#### In MoonBit

- The help library is tide-cli's help package, copied into the tool by `tide-cli new` and kept by `upgrade`. It imports nothing but `moonbitlang/core`, so a module tide-cli did not make takes it by copying `help/` from a new tool's scratch directory.
- The enum of the tool's commands implements `Command`, each variant answering its `CommandHelp` (its name, its group, its text, its arguments); an enum of refusal codes implements `Table`; a topic is a `Topic`. `Help::new` assembles them, `.topic`, `.table` and `.constant` add the rest.
- A command or a refusal code whose variant has no arm in its `match` fails `moon check --deny-warn`, and a command without text fails `@help.check`.
- The same description parses argv (`Help::parse`), so help and parser never disagree.
- An argument every command takes is given to `Help::new`, never repeated in a `CommandHelp`. `help all` lists it once, on the tool's own page, and says before the commands that each takes it; `<command> --help`, read alone, lists it after the command's own.
- A command's verbs are the `values` of its positional `verb` ([handle](help:handle) shows the code).
- An option that takes several values is declared `repeatable=true` (`--flow a --flow b`), never a comma list; `args.values` holds them in order.
- A placeholder is the name of a constant in braces after `const:` (`Help::constant`), of a table after `table:` (`Help::table`); a message names a topic by `Help::reference`.
- `@help.check(manual())` in a test is the help library's `check`: every command has text and a group, every argument and refusal code has help, every placeholder and topic link names something, every topic opens with a sentence, none is named `all` and no two share a name. It names every fault at once; it does not count options or read shared flags ([compose](help:compose)).

##### Its interface

````moonbit
// Generated file, DON'T EDIT IT
package "sunfmin/tide-cli/help"

import {
  "moonbitlang/core/argparse",
  "moonbitlang/core/debug",
  "moonbitlang/core/json",
}

// Values
pub fn[C] check(Help[C]) -> Unit raise Faults

pub fn[T : @json.ToJson] nullable(T?) -> @json.Json

pub fn[T : Table] table_markdown(Array[T]) -> String

pub fn tagged(String, Array[(String, @json.Json)], verb? : String) -> @json.Json

pub fn words(@json.Json) -> String

// Errors
pub(all) suberror Faults {
  Faults(Array[String])
}
pub impl Show for Faults

// Types and methods
type Arg
pub fn Arg::flag(String, help~ : String, short? : Char, field? : FieldType, key? : String, verbs? : Array[String]) -> Self
pub fn Arg::option(String, help~ : String, value_name? : String, default? : String, env? : String, values? : Array[(String, String)], short? : Char, repeatable? : Bool, field? : FieldType, key? : String, verbs? : Array[String]) -> Self
pub fn Arg::positional(String, help~ : String, required? : Bool, values? : Array[(String, String)], own? : Array[String], field? : FieldType, key? : String, verbs? : Array[String]) -> Self

type CommandHelp
pub fn CommandHelp::new(String, group~ : String, text~ : String, args? : Array[Arg], stream? : Bool, json? : Bool, request? : Bool) -> Self
pub fn CommandHelp::stream(Self) -> Bool

#derive(Eq, @debug.Debug)
pub(all) enum FieldType {
  Text
  Whole
  Switch
  Code(String)
  Optional(FieldType)
  List(FieldType)
}

type Fields
pub fn Fields::command(Self) -> String raise @json.JsonDecodeError
pub fn Fields::end(Self) -> Unit raise @json.JsonDecodeError
pub fn[T : @json.FromJson] Fields::need(Self, String) -> T raise @json.JsonDecodeError
pub fn Fields::new(@json.Json, @json.DecodeContext) -> Self raise @json.JsonDecodeError
pub fn[T : @json.FromJson] Fields::optional(Self, String) -> T? raise @json.JsonDecodeError
pub fn[T : @json.FromJson] Fields::or(Self, String, T) -> T raise @json.JsonDecodeError
pub fn Fields::unknown(Self, String, String?) -> @json.JsonDecodeError
pub fn Fields::verb(Self) -> String? raise @json.JsonDecodeError

type Help[C]
pub fn[C] Help::command_help(Self[C], String) -> String raise Faults
pub fn[C] Help::command_named(Self[C], Array[String]) -> String?
pub fn[C, V : Show] Help::constant(Self[C], String, V) -> Self[C]
pub fn[C] Help::index(Self[C]) -> String raise Faults
pub fn[C] Help::json(Self[C], Array[String]) -> Bool
pub fn[C] Help::manual(Self[C]) -> String raise Faults
pub fn[C : Command] Help::new(String, text~ : String, args? : Array[Arg], commands~ : Array[C]) -> Self[C]
pub fn[C] Help::parse(Self[C], Array[String], env? : Map[String, String]) -> Parsed[C]
pub fn[C] Help::paths(Self[C], served~ : (C) -> Bool) -> Array[(C, String, String)]
pub fn[C] Help::reference(Self[C], Topic) -> String
pub fn[C : Command] Help::request(Self[C], C, @argparse.Matches) -> Result[@json.Json, String]
pub fn[C] Help::request_source(Self[C], rewrite~ : String) -> String
pub fn[C, T : Table] Help::table(Self[C], String, Array[T]) -> Self[C]
pub fn[C] Help::topic(Self[C], Topic) -> Self[C]
pub fn[C] Help::topic_help(Self[C], String) -> String raise Faults

pub enum Parsed[C] {
  Answer(String)
  Run(C, @argparse.Matches)
  Refused(String)
}

type Topic
pub fn Topic::new(String, String) -> Self

// Type aliases

// Traits
pub(open) trait Command {
  fn help(Self) -> CommandHelp
}

pub(open) trait Table {
  fn code(Self) -> String
  fn help(Self) -> String
}
````

### `tide-cli help state`

The process holds nothing: the truth lives in the world (files, other CLIs, the tool's own database), and each request reads it again, never from memory.

- No daemon state, no cache that is the truth, no file only this tool understands. The one exception is the tool's own database, its schema declared in code and exported as JSON by a command ([database](help:database)).
- Every write is idempotent: run twice, same world.
- Kill it anywhere and the next run finishes the job from what it reads.

#### Writes

- A write is whole: to a temp file beside the target, flushed, renamed over it, so a kill leaves the old file or the new. A write to the tool's own database is one transaction instead.
- Writes that may run at once take an exclusive lock on a file of its own (the rename replaces the target's inode); a read needs none. Without a lock, the help says to run one at a time.
- Writing what is already there changes nothing, version included, and answers `"changed": false`.
- A write to the tool's own store that changed something appends its changes in its transaction, and a read answers the store's cursor, so a caller follows on from it with `changes --since` ([database](help:database)).
- A write answers `changed` and takes `--dry-run`, which answers what the write would and writes nothing. It decides from its arguments alone, reading no credential or environment, so it runs and is tested without them; a write to the tool's own database decides from the store too ([database](help:database)). A tool that only reads needs no dry run.
- A write that changed something answers `undo` beside `changed`: the command lines, in order, that put the world back as it was, built in the pure package from what the write decided. A write that changed nothing answers no `undo`, and `--dry-run` answers the `undo` the write would. Each line is itself a write of the tool, under these same rules: idempotent, with `--dry-run`, answering its own `undo`. An agent that may not ask acts on a write it can take back ([beliefs](help:beliefs)); to make a delete undoable, keep what it deletes.
- An `undo` line never carries a secret value: a command line lands in argv and in its caller's logs. A write whose undo would restore one keeps what it replaces or deletes sealed, never in plaintext, and its line names that copy without its value (`<tool> restore <ref>`); a write that keeps no sealed copy is irreversible, as below. A line that reads the value on stdin is no undo: whoever runs it holds no copy to give.
- A write that cannot be undone (it sent something out, it deleted what it holds no copy of) says so in its help, and answers `"undo": null` with `irreversible` saying why; its `--dry-run` answers the same, so the caller knows before it runs. The runtime's `job cancel` and `job resume` answer the same field.

#### In MoonBit

- tide-cli's runtime has no `Undo` type: a write's `Answer` writes `undo`, or `"undo": null` with `irreversible`, in its `ToJson`, as the skeleton's `core/json.mbt` does.

### `tide-cli help handle`

A command is data: the parser turns it into a `Request`, one function `handle` answers it with an `Answer`, and the CLI only carries them.

- `Request` and `Answer` are types of a pure package, each read and written as JSON. The `Answer` is the JSON the command prints ([output](help:output)); a refusal is an `Answer` too.
- Every command runs through one function, `handle(Request) -> Answer`, in an effect library package: the package that reads the world, asks the pure packages, and acts.
- The binary is: parse, `Request`, a transport, `Answer`, print, exit code. The transport is in-process (a call to `handle`) or HTTP to a server's `handle` ([serve](help:serve)); nothing else differs.
- The HTTP API's bodies are `Request` and `Answer` themselves: there is no second schema of the API to keep in step.
- The exit code and the HTTP status are both derived from the refusal, in the pure package that holds the refusal codes, so a local run and a remote call answer the same: same JSON, same exit code.

#### Their JSON

The skeleton's core package gives each the JSON shape below; a new command keeps it, and a template written by hand copies it.

- A `Request` is tagged: the command's name, in snake case, under `command`, and its fields beside it. `doctor` is `{"command": "doctor"}`; `add` is `{"command": "add", "text": "…", "id": null, "dry_run": false}`.
- A command with verbs holds a type of its own, tagged `verb`, its verb's name in snake case: both tags in one object, `{"command": "session", "verb": "refresh", "refresh": "<token>"}`. The tag is `verb` whatever the tool calls its verbs.
- A command with verbs and fields common to every verb keeps those fields once, beside its verbs, still one object: `{"command": "store", "verb": "push", "dry_run": false, "dir": null}`, never the verb an object of its own nested under a field's name.
- An `Answer` is untagged: each kind prints its fields alone, `{"findings": […]}` for `doctor`, with no tag naming it. JSON read back is the first kind whose fields fit it, so a kind whose JSON another would also read goes ahead of that other.
- A refusal is `{"error": "<summary>", "faults": [{"code", "message", "fix"}]}` ([output](help:output)), each `code` a refusal's name in snake case, `"usage"`.

#### Which machine it reads

- `handle` reads only the machine it runs on. Run locally, that is the caller's; served, the server's.
- A command that needs the caller's machine (its files, its CLIs, its environment) has the client read it and put what it read in the `Request`, as the effect package passes what it read to a pure package. `handle` then decides from the `Request`, wherever it runs.
- Each command's help says which side it reads: the caller's machine, through the `Request`, or the machine `handle` runs on.

#### In MoonBit

`Help::parse` parses argv; `Request` and `Answer` are enums in a pure package, and `async fn handle(Request) -> Answer` is in the effect package ([packages](help:packages)). The `Answer`'s JSON is what `--json` prints and `serve` sends; without the flag the command prints its words, `Answer::words` ([output](help:output)).

##### A command's fields, declared once

The manual is the one home of a command's shape. Each argument that is a field of its command's `Request` declares it on `@help.Arg`:

- `field=`, its type: `Text` a `String`, `Whole` an `Int32`, `Switch` a flag's `Bool`, `Code("Role")` a `@help.Table` type whose JSON is its code, `Optional(…)` its value or `null`, `List(…)` a repeatable option's values. An option with a `default` reads it when the argument, or the key, is left out.
- `key=`, its JSON key, when it is not the argument's name in snake case.
- `verbs=`, the verbs that take it; with none, it is a field beside every verb.

A command that is no request, such as `help` or `serve`, says `request=false`; a verb the binary answers itself, such as `job run`, is in its positional `verb`'s `own`.

From that, `Help::request_source` writes `core/request.mbt`: the `Request`, one variant per command, a command's verbs an enum of its own, `<Command>Verb`, and their `ToJson` and `FromJson` in the shape above, refusing a key they do not know. `Help::request` reads a command's argv into that JSON, refusing a field its verb needs and was not given, so `main` turns every command into its `Request` in one arm. `cmd/main`'s test holds the file to the manual, and run with `<NAME>_REQUEST=write` writes it again; `core/moon.pkg` leaves it out of `moon fmt`.

A new command is then its help in `cmd/main/main.mbt`, each field declared, `core/request.mbt` written again, and its arm in `handle`: three files, one of them generated. A new kind of `Answer` adds `core/core.mbt` and `core/json.mbt`, whose JSON is still written by hand; its words come from that JSON until `core/words.mbt` gives it an arm.

The example below is a command with two verbs and a flag beside them: its help, then the `Request` generated from it.

```moonbit
/// In `cmd/main`: each command answering its help, each argument of a
/// request declaring its field. `core/request.mbt` is generated from it.
pub(all) enum Command {
  Note
}

pub impl @help.Command for Command with fn help(self) {
  match self {
    Note =>
      @help.CommandHelp::new(
        "note",
        group="Run by the agent",
        text="Adds or removes a note.",
        args=[
          @help.Arg::positional("verb", help="What to do.", values=[
            ("add", "Adds a note."),
            ("remove", "Removes a note."),
          ]),
          @help.Arg::option(
            "text",
            help="For `add`, the note's text.",
            field=Text,
            verbs=["add"],
          ),
          @help.Arg::option(
            "id",
            help="For `remove`, the note's id.",
            field=Text,
            verbs=["remove"],
          ),
          @help.Arg::flag(
            "dry-run",
            help="Answer what it would do, and do nothing.",
            field=Switch,
          ),
        ],
      )
    // …
  }
}

/// `Run(command, args)` as its `Request`, or a `usage` refusal's message:
/// one function for every command, the manual reading each field.
pub fn request(
  manual : @help.Help[Command],
  command : Command,
  args : @argparse.Matches,
) -> Result[Request, String] {
  match manual.request(command, args) {
    Ok(json) => Ok(@json.from_json(json)) catch { error => Err("\{error}") }
    Err(why) => Err(why)
  }
}
```

```moonbit
// Generated from the manual by `TIDE_CLI_REQUEST=write moon test --target native rules/verbs`: never edit it by hand.

/// A command, as data: what the binary parsed, one variant per command of
/// the manual, each field declared by an argument of the command.
#derive(Eq, Debug)
pub(all) enum Request {
  /// `note`, as `--help` says.
  Note(NoteVerb, dry_run~ : Bool)
}

/// The verbs of `note`.
#derive(Eq, Debug)
pub(all) enum NoteVerb {
  /// `note add`: Adds a note.
  Add(text~ : String)
  /// `note remove`: Removes a note.
  Remove(id~ : String)
}

/// The request as JSON: its command under `command`, its verb under `verb`,
/// its fields beside them, an optional field `null` when `None`.
pub impl ToJson for Request with fn to_json(self) {
  match self {
    Note(Add(text~), dry_run~) =>
      @help.tagged("note", [("text", ToJson::to_json(text)), ("dry_run", ToJson::to_json(dry_run))], verb="add")
    Note(Remove(id~), dry_run~) =>
      @help.tagged("note", [("id", ToJson::to_json(id)), ("dry_run", ToJson::to_json(dry_run))], verb="remove")
  }
}

/// The request `json` holds, every key known: what [ToJson] writes, an
/// optional field or a flag also left out.
pub impl @json.FromJson for Request with fn from_json(json, path) {
  let fields = @help.Fields::new(json, path)
  let request : Request = match (fields.command(), fields.verb()) {
    ("note", Some("add")) =>
      Note(Add(text=fields.need("text")), dry_run=fields.or("dry_run", false))
    ("note", Some("remove")) =>
      Note(Remove(id=fields.need("id")), dry_run=fields.or("dry_run", false))
    (command, verb) => raise fields.unknown(command, verb)
  }
  fields.end()
  request
}
```

##### Their JSON

`derive(ToJson)` writes an enum as `["Add",{"text":"hi","dry_run":false}]`, and its tagging options are deprecated, so the `Request`'s JSON is generated as above and the `Answer`'s written by hand, in the shape above, and a round-trip test holds each variant to it.

- An optional field is its value or `null`, never MoonBit's array: `ToJson::to_json` on an `Option` writes `Some(4)` as `[4]` and `None` as `[]`. The generated `Request` and an `Answer`, in `core/json.mbt`, write one with `@help.nullable`; an `Answer` reads it back with `optional_from`, which reads `null` or no field as `None`.
- A refusal is the `Answer`'s variant `Refused`.

##### A tool whose `Request` is written by hand

A tool made before skeleton 23 writes its `Request` and its JSON by hand, and `tide-cli upgrade` leaves them: it rewrites `core/request.mbt` only beside a `cmd/main/main.mbt` still the skeleton's. To adopt the generator, declare each field in the manual, add the skeleton's test of `core/request.mbt` to `cmd/main` and `core/moon.pkg`'s `formatter`, run `<NAME>_REQUEST=write moon test --target native -p <name>/cmd/main` once while the hand-written `Request` still builds, then delete it, its verbs' enums and their JSON, and turn `main`'s arms into the one that calls `Help::request`. A key that differs from its field's name keeps its JSON with `key=`.

### `tide-cli help capabilities`

Every tool has the core; a database, a server, jobs, streams, sessions, operators, support and bringing a target to a wanted state are capabilities it chooses, and a tool that does not need one does not take it.

#### Which one a command needs

- It sets something up, installs, configures, provisions, connects, pairs, onboards or repairs it (a machine, an account, a repository, a tenant, a device), or says why that does not work: `converge` ([converge](help:converge)), not a sequence of steps.
- It keeps data of its own: `db`, or `postgres` where many servers share it ([database](help:database)).
- It is called from another machine: `serve` ([serve](help:serve)); by users who log in, `session` too ([sessions](help:sessions)); by staff with roles, `operators` ([operators](help:operators)).
- It runs longer than its caller waits: `jobs` ([jobs](help:jobs)).
- It reads or writes line by line as it goes: `stream` ([streams](help:streams)).
- Its users write in and are answered: `support` ([support](help:support)).

#### What there is

- **The core**, in every tool: the pure packages, `handle` ([handle](help:handle)), the help, the gate, the fits (slimfit, truefit, docfit).
- **The capabilities**: `db` ([database](help:database)), `postgres`, the same store on Postgres for many servers sharing one database ([database](help:database)), `serve` ([serve](help:serve)), `jobs` ([jobs](help:jobs)), `stream` ([streams](help:streams)), `session` ([sessions](help:sessions)), `operators` ([operators](help:operators)), `support` ([support](help:support)), `converge`, a target brought to a wanted state from any other ([converge](help:converge)). A tool has one store, `db` or `postgres`, never both. `jobs` brings `db` and `stream`; `session` and `operators` need `db` and `serve`; `support` needs `db`, `serve`, `session` and `operators`. So a tool on one store has none of what needs the other (`session`, `operators` and `support` need `db`): `tide-cli add` refuses them `one_store`, naming the new tool to add them in, never one store beside the other.
- The rules of the database, HTTP and listening hold only for a tool with a store or `serve`; a core tool has none of them.

#### The libraries

On MoonBit's native target the capabilities rest on these libraries; `add` imports their modules into the tool's `moon.mod` at the versions tide-cli's own `moon.mod` pins: `db` imports `moonbitstack/moonsqlite@0.4.3` and `moonbitstack/moondb@0.3.3`; `postgres` imports `moonbit-community/postgres@0.1.4` and `moonbitlang/async@0.22.11`; `session`, `operators` and `support` import `moonbitlang/x@0.5.10`.

- `db`: `moonbitstack/moonsqlite`, SQLite vendored, so no host library is needed.
- `postgres`: `moonbit-community/postgres`, a pure MoonBit async client and pool.
- `serve`: `moonbitlang/async`'s `http` server and client, which the toolchain ships in its core: no module to pin.
- `jobs`: a row in the store, its runner a process of `moonbitlang/async`'s `process`.
- `stream`: one JSON line per event over `moonbitlang/async`'s HTTP and stdout.
- `session`, `operators`: `moonbitlang/x`'s `jwt` and `crypto`, and core's `env.rand`.
- `converge`: none; it reaches the target only through the tool's own functions.

That runtime is async throughout: `handle` is an `async fn`, the binary's `main` too.

#### The runtime

What every tool would otherwise write again (opening and migrating the store, the HTTP transport and server, the job runner, the stream) belongs in one runtime, kept in tide-cli, with only the capabilities a tool chose. `tide-cli add <capability>` copies it into the tool and records the choice, and `tide-cli upgrade` rewrites the copy. Until tide-cli adds a capability (`tide-cli add --help` lists those it does), a tool that needs it builds it on the library above, in its effect package, by the rules of its topic.

A tool's own code is its `Request` and `Answer`, its `handle`, its list of migrations, its commands. The runtime's copy is never edited in the tool: code edited in each tool cannot be brought back to one home.

### `tide-cli help database`

A tool with `db` keeps its own data in one SQLite database that belongs to `handle`, not to a server, so a local run and a served one read and write the same way.

A tool chooses one store when it is built: `db`, SQLite, for a tool whose data lives on the machine it runs on, a CLI's; `postgres`, below, for a tool that runs as many `serve` processes, on one machine or more, reading and writing the same data at once. Its migration steps are written in one SQL dialect, so a tool has one store, never both.

- SQLite built into the tool, at the one version the runtime pins; the journal in WAL mode.
- A write is one transaction: the database's data is never written by temp file and rename ([state](help:state)), and a kill leaves the transaction whole or not begun.
- A write that reads first takes the write lock first: its transaction is immediate. A deferred one reads under a shared lock, and when another write commits before it writes, SQLite refuses it `database is locked` at once, whatever the busy timeout, since what it read is stale. Served, writes come at once from many requests; the skeleton's `add` takes the lock first, its dry run, which writes nothing, does not.
- The default path is in the XDG data directory, `$XDG_DATA_HOME/<name>/<name>.db` (`~/.local/share` when unset); `--db <path>` or the environment variable `<NAME>_DB` overrides it.
- `handle` reads it again on each request, holding nothing between them.
- A write's `--dry-run` ([state](help:state)) runs the write's own transaction, its reads and its decision, and neither writes nor commits: it answers as the write would, `not_found`, `changed` or the id a new row would get, from what the store holds. It opens the store as every command does, migrating it, and reads nothing else: no credential, no network, no environment but what finds the store. The skeleton's `add` is one, its test holding that the store has no row of it after.

#### Migrations

- Opening the database migrates it, idempotently. Its version is SQLite's `user_version`; the steps are an ordered list in a pure package, step `n` taking the store from version `n - 1` to `n`, each step and its `user_version` written in one transaction. Processes and threads that open it at once, a store not yet made included, each wait their turn, so it is made and migrated once and nothing opens it first to warm it.
- A store at a version newer than the binary knows is refused: `store_newer`, its fix to upgrade the tool. It is never written by an older binary.
- Steps are only appended: a released step is never edited, since stores already past it will not run it again.

#### Changes

A store keeps what its writes changed, and anyone reads it from a cursor on: a caller that must notice a change, an agent waiting for one or a GUI showing it at once, follows the changes instead of reading the whole store again and again.

- A write that changed something (`"changed": true`) appends, in its own transaction, one row per thing it changed to the runtime's table `changes`: `{cursor, at, kind, id, from, to}`, `kind` the tool's name for the thing (`entry`), `id` its id as text, `from` and `to` its JSON before and after, `null` for one created or deleted, its personal fields masked as answers mask them ([operators](help:operators)). A write that changed nothing (`"changed": false`) and a `--dry-run` append nothing, and a reader never sees a change whose write did not commit. A write that commits without appending is drift the generator's `doctor` names, `changes` ([alignment](help:alignment)).
- The cursor is opaque: a string the tool hands out and takes back, which a caller never compares or parses. On the table `changes` it is the row's `seq`, which only grows, as text.
- A read answers the store's cursor beside its data, read in the same transaction (on Postgres the read's transaction is `REPEATABLE READ`, one snapshot for both): the skeleton's `get` and `db export` do. A caller reads once whole, then `changes --since` that cursor, missing no change and seeing none twice.
- `<name> changes [--since <cursor>] [--kind <kind>] [--limit N]` answers `{"changes": […], "cursor"}`: the changes after the cursor, oldest first, at most 100 unless `--limit` says, and the cursor to pass next; with no `--since`, every change kept. With `--follow` it is a stream ([streams](help:streams)): one event per change as its write commits, read every 20 ms as `job follow` reads, no daemon; its reader ends it, `closed` at the next change it cannot print. Served, `/changes` is a stream path of `help api`. Every tool with a store has it, answered by the runtime, whose stores bring `stream` for it: one that mounts none is drift the generator's `doctor` names, `changes`, its fix to mount it, then append in each write, as one task ([alignment](help:alignment)).
- Changes are kept 7 days, unless the store's config says otherwise (`changes.retention_days` of `runtime_config`). A write prunes those older as it appends; no daemon does. A `--since` older than what is kept is refused `cursor_expired`, its fix to read the store whole again and take that read's cursor.
- On Postgres, sequence values commit out of order: a reader past seq N+1 would skip an N that commits after it read. So an append first takes the table's lock, `LOCK TABLE changes IN EXCLUSIVE MODE`, held to its commit, and changes commit in the order of their seqs; readers do not wait for it. On SQLite the one writer orders them.
- A tool whose store is an append-only log keeps no table `changes`: its log is its changes, each event one change, `{cursor, at, kind, id, event, data}`, the event's type and data in place of `from` and `to`, its cursor the log's position. A log never pruned never answers `cursor_expired`. Every change has `cursor`, `at`, `kind` and `id`.
- A tool whose store is its own, not the runtime's (an event log on a driver), is not asked for `changes`: its log is its history. One that mounts a `changes` command of its own all the same, taking `--since`, `--kind`, `--limit` and `--follow` and answering as above, keeps it whole: each of its writes records its change in the transaction it commits; on a log, writing the event is that record. A write that records its change some other way the doctor cannot read is a departure from `changes`, its decision record saying how ([alignment](help:alignment)).
- Only the store's changes are recorded: files and other CLIs are the world, not the tool's ([state](help:state)). The runtime's own tables, of jobs, sessions, operators and support, append none: a job has `job follow`, and an operator's write its row of the audit.

#### The runtime's tables

A store holds the runtime's tables beside the tool's: `runtime_config`, `changes`, and with `jobs`, `session`, `operators` or `support` that feature's tables; on Postgres `store_version` too. The store answers which tables are the tool's own, which the runtime's, and which a wipe empties, derived from the runtime's migration steps, so a tool never names a table of the runtime's by hand nor lists the schema itself.

A tool's "delete all the user's data" (a wipe) does, with each:

- Its own tables, as the store answers them: deletes their rows.
- `changes`: deletes its rows, since its `from` and `to` hold the user's data. Its cursor still only grows, so a follower's cursor stays valid.
- `runtime_config`, and Postgres's `store_version`: never touches them. They hold the store's versions, not the user's data; a store with them deleted would migrate its tables again over the ones it holds. The runtime refuses a delete of their rows, or a truncate on Postgres: `runtime_config is the runtime's: a tool never deletes its rows`, failing the whole wipe's transaction.
- The tables of jobs, sessions, operators and support: leaves them to their own commands ([jobs](help:jobs), [sessions](help:sessions), [operators](help:operators), [support](help:support)).

#### Export

The schema is declared in code, and a `db` command answers the whole store as JSON (`<name> db export`), so the database is never a file only this tool understands.

#### Postgres

The runtime's `postgres` is the same store on Postgres, each rule above held the Postgres way.

- `--db <URL>`, the shared flag for a URL in place of the one for a path, or `<NAME>_DB` is its connection string (`postgres://user@host/db`, or `host=/run/postgresql dbname=db`). It has no default: with neither, `no_store_url`.
- Opening it migrates it with the tool's same ordered steps. Its version is the one row of the table `store_version`; each step and its version are one transaction that first takes a transaction-scoped advisory lock (`pg_advisory_xact_lock`) and reads the version again, so servers that open it at once wait their turn and it is migrated once. A store newer than the binary is refused, `store_newer`.
- A write is one transaction: a kill or a lost connection rolls it back, so it is whole or not begun.
- A write that reads first locks what it decides from before it reads, under Postgres's default isolation, read committed: `SELECT … FOR UPDATE` for rows that exist, `LOCK TABLE <table> IN SHARE ROW EXCLUSIVE MODE` when it decides from rows that may not (the next number, a name not yet taken). Without it, two servers decide from the same read and both write.
- A write's `--dry-run` runs the write's own transaction and rolls it back.
- With `jobs`, the job tables are migrated after the tool's steps, their version kept in `runtime_config` as SQLite's are, and the runtime's jobs run there.
- `<name> db export` answers the same JSON as SQLite's, the tables of its schema but `store_version`: an integer or a float a number, a boolean a boolean, `bytea` lowercase hex, any other type its text.
- Its tests run on a throwaway cluster of their own: a temp dir holding a copy (a clone where the filesystem has them) of a data directory `initdb` made once per host and Postgres version in the user's cache, `pg_ctl` starting it on a unix socket there, stopped and removed when the test ends. No container, no account, no server shared between tests. The Postgres script, the skeleton's, which the generator's `new --with postgres` writes, and `upgrade` writes for a tool whose manifest takes the runtime's `cluster` without `postgres` (its tests run on a database of another's), names the Postgres they run, refusing a host without it with the line that installs it, and starts and stops a cluster, first removing this user's System V shared-memory segments a killed postmaster left (none attached, its creator dead), so killed runs never use up the host's; the runtime's `cluster` is one, for a test. The skeleton's tests start one each, and its gate one more for its server.
- How many of those tests run at once is capped by a test group of the test runner's, in a file `new`, `add postgres` and `upgrade` write and `doctor` finds missing: each cluster takes one System V shared-memory segment, a macOS host has 32 in all (`kern.sysv.shmmni`), and the test runner otherwise runs as many tests as the host has cores, so two runs side by side fail with `could not create shared memory segment: No space left on device`. A test of the tool's own that starts a cluster belongs under the group's filter; the file says the cap and how it was measured.

#### In MoonBit

`tide-cli add db` adds the capability to a tool `tide-cli new` made: the runtime `db/`, its tests, and the store's commands, so the tool writes only its migrations (`core/migrations.mbt`) and its writes, each through `store.write`.

- SQLite is `moonbitstack/moonsqlite`, which vendors it, pinned in the tool's `moon.mod`. An immediate transaction is `BEGIN IMMEDIATE`.
- tide-cli's runtime is async throughout, on `moonbitlang/async`, its stores too.
- On Postgres the client is `moonbit-community/postgres`, a pure MoonBit async client and pool; `tide-cli add postgres` adds it as `add db` adds SQLite, and a refusal never shows the URL's password.
- That client connects over TCP only, so a test's throwaway cluster listens on a free loopback port, not a unix socket: `initdb` into a temp directory and `pg_ctl` started there, stopped and removed when the test ends.

### `tide-cli help serve`

A tool with `serve` answers its `handle` over HTTP too, so a client on another machine runs the same commands with the same answers.

`tide-cli add serve` adds the capability to a tool `tide-cli new` made: the runtime `serve/`, which holds every rule below but auth and the load balancer's proxies, and its tests, so the tool writes only how its own requests and answers map onto it: each refusal's status, beside its exit code, and each request's file fields.

#### Builds

- One binary of the tool's one name holds it all: `handle` in the process, `<name> serve`, and the client, chosen by `--server <url>` or the environment variable `<NAME>_SERVER`. With neither, it calls `handle` in the process.

#### HTTP

- HTTP/1.1 and JSON, served and called with `moonbitlang/async`'s `http`. Each command has one path, derived from the manual's commands: `POST /<command>`, or `POST /<command>/<verb>` for each verb its positional `verb` lists. The client takes the path from the `Request`'s JSON, its `command` and `verb`. The request body is the `Request`, the response body the `Answer`, both JSON whatever the client prints: `--json` is never sent, as the client says the answer in words or JSON itself. The status is derived from the refusal as the exit code is ([handle](help:handle)).
- The body is the tool's whole `Request` as its `ToJson` writes it, not the subcommand's arguments alone. A `--dry-run` left out is false.
- The path routes and authenticates; the body alone says which command `handle` runs. An unknown path is refused `unknown_path` (404), a body that is not a `Request` `bad_request` (400). A caller of an open path is anyone, whatever its body names, so `handle` decides from the caller's identity, never from the path it was sent to.
- `<name> help api`, made from the same help, lists every path with its command's line, derived each time it is asked for: never a second home of the API.

#### Files

- A command that takes a file, such as a photo, has a file parameter. Locally it is a path, `--photo <path>`; over HTTP the body is `multipart/form-data`, the part `request` the `Request` as JSON, in which the file is the name of its part, and a part of that name holding the file.
- The tool declares how large a file may be once, a constant of its core; a larger file is refused `too_large` (413), locally before it is read, served as soon as the server has read past the limit and the room the request beside it takes.
- On the server each file is written to a directory of its own, the field naming its part rewritten to its path there, and removed once `handle` has answered.
- A stream or a job takes no file.

#### Listening

- `serve` listens on `127.0.0.1` by default, without auth, and refuses any other address without an authenticator (`not_loopback`); an address it cannot listen on, such as a port in use, is refused `listen_failed`. Port 0 takes a free one.
- Once it listens it prints `{"serving": "<url>"}` on stdout, written at once, not buffered: a caller waits for that line to know the URL.
- A client that cannot reach `--server`, or is answered what is not an answer, is refused `no_server` (502).
- A tool serves another machine only with an authenticator, and only once its own decision record decides its auth: how a caller logs in, and how its credential is issued and kept.

#### Auth

- The tool's core defines its caller's identity, an enum of its own (`Anyone`, `Operator`, `User(id)`), and `handle` takes it beside the `Request`. Whether a caller may do a command is `handle`'s to answer, from it.
- The authenticator reads the request's headers and answers the identity or a refusal, `no_credential`, `bad_credential` or `credential_expired` (401), or `forbidden` (403). The paths any caller may call (a health check, the login itself) are listed as open, never authenticated.
- A command run in the process, with no HTTP, has no request to authenticate: the tool passes `handle` the identity its help names for a local run.

#### Behind a load balancer

- HTTPS ends at the load balancer: `serve` speaks plain HTTP. Its data is in the Postgres store ([database](help:database)), each process stateless.
- The client's address is read from `X-Forwarded-For` only for a request from a proxy the tool names as trusted; otherwise it is the peer.
- `GET /healthz` answers 200 `{"live": true}` while the process serves; `GET /readyz` answers 200 `{"ready": true}` while it is not draining, else `not_ready` (503). Neither is authenticated.
- Sent SIGTERM, the server takes no new connection, answers `/readyz` `not_ready`, and ends once every request it is answering is answered, within a bound under what its container is given to stop: past it, it cuts what is left. A connection a client keeps open, idle, never holds it.
- Each request has an id, its `X-Request-Id` or one made up, which the answer carries back; every request is one JSON line on stderr, `{"request_id", "client", "method", "path", "status", "ms"}`.

### `tide-cli help jobs`

A tool with `jobs` runs a long command as a job: a row of its database, run by a process of its own, answered at once and followed later.

- Each command declares itself quick or a job, in its pure package; its help says which.
- A job command answers at once `{"job": "<id>", "status": "queued"}` with exit 0. With `--wait` it waits and answers the job's final `Answer`; `--timeout <seconds>` bounds the wait, and a timeout answers the job's state, `"timed_out": true`, under an exit code of its own: the runtime's `TIMED_OUT`, 3.
- A job is a row of the tool's database, run by `<name> job run <id>` in its own process: spawned detached by the CLI, or by `serve`, with the same code.
- Its subcommands: `job list`, `show`, `wait`, `follow`, `cancel`, `resume`. Served, `wait` is a long poll; `run` is the binary's own, never sent to a server. `follow` is a stream ([streams](help:streams)): the job's events, kept in the database as its command emits them, then its answer.
- The job tables are the runtime's, migrated after the tool's own steps, their version kept in the table `runtime_config`.

#### Lost and resumed

- The runner beats a lease in the job's row, 10 seconds unless `<NAME>_JOB_LEASE_MS` says otherwise. A job past its lease is lost, and any command that reads it answers so: none has to be running to notice.
- A job is written in idempotent steps, each checkpointed in the database, so the runner that takes a lost job on continues from the last one done.
- A runner takes the job it was spawned for, else the oldest job queued or lost, so the next runner to take a job also takes a killed runner's: on any process, or any server sharing a Postgres store. `job resume <id>` queues a lost job again and spawns its runner at once.
- A step that cannot be repeated (a payment, a message sent) fails the job if it was lost there, with the fix: run it again.
- `serve` resumes its own lost jobs when it starts.

#### How many run

- At most N jobs run at once: by default half the cores, set by a flag or `<NAME>_JOBS` and kept in the database's config. The rest queue.
- Each runner, as it ends, takes the next queued job. There is no daemon: the queue is the database, and the runners are the tool's own processes.
- On Postgres ([database](help:database)) the queue and the cap are every server's: a runner takes a job in a transaction that holds the job table, so each job is taken by one runner and the cap counts them all.

#### In MoonBit

`tide-cli add jobs` adds the capability to a tool `tide-cli new` made, with `db` and `stream`, which it needs: the runtime `jobs/`, the queue, the runner, its lease and its steps, with its tests; and `tick`, the example job, for the tool's own to replace. A job command's code runs each step through `job.step` and emits through `job.emit`.

- A runner is a process spawned detached with `moonbitlang/async`'s `process`, and its work is async tasks of `moonbitlang/async`. It leads a session of its own (setsid(2), through perl), with no controlling terminal, before `spawn` returns (from skeleton 38): a caller whose process group is killed as it ends, or whose terminal hangs up, as an agent's tool command is, does not end it.
- A runner that cannot be spawned, perl not on PATH or not executable, is refused `no_runner`, naming perl and that its fix is to put perl on PATH (from skeleton 41); the job queued for it is canceled, so no runner spawned later runs it unasked, and the command is run again.

### `tide-cli help streams`

A tool with `stream` has commands whose output is a stream: one JSON event per line, the last line its answer.

- Each command declares itself a stream or not; its help says which.
- A stream command's stdout is NDJSON: one `{"event": …}` per line, then its `Answer` as the last line. The exit code is derived from that last line, as any command's is from its answer ([output](help:output)).
- Its `handle` also takes a reader and an event sink. Locally the reader is stdin and the sink is stdout. The reader is fed a chunk at a time, never read to its end at once, so a stdin of any length streams through in bounded memory.
- An event that cannot be written, its reader gone (`| head -1`, a client that left), refuses `closed`: the command stops there and the process ends quietly, nothing on stderr.
- Remotely, the client sends a chunked request body, the `Request` as its first line and then stdin as it is read, and the server answers a chunked body, status 200, each line as it is emitted: both NDJSON, the answer byte for byte what the CLI prints locally. Both bodies flow at once, so the client is the runtime's own socket, not an HTTP client that sends a whole body before it reads. Once the command has answered, the server shuts its side and reads the rest of stdin, dropped, until the client ends it or closes, a few seconds at most, then closes: closing with stdin unread would reset the connection, and the client would lose the end of the answer. The client closes as soon as it has the answer, so a stdin that never ends (a terminal's) does not keep the stream open.
- `<name> help api` marks each stream's path.
- `job follow` streams a job's events by reading them from the database ([jobs](help:jobs)): the runner keeps each event its command emits as a row.
- `changes --follow` streams the store's changes as their writes commit, read from the database the same way ([database](help:database)): every tool with a store has it, whether or not it chose `stream`.
- No SSE, no WebSocket. A browser client, once one exists, gets an SSE encoding derived from the same events, `changes --follow`'s among them.

#### In MoonBit

`tide-cli add stream` adds the capability to a tool `tide-cli new` made: the runtime `stream/`, its events, `closed` and its run here, and with `serve` the HTTP of streams in `serve/`, each with its tests; and `count`, the example stream, for the tool's own to replace.

- A command declares itself a stream once, in its help (`stream=true`): its page says so, the binary runs it as one, and `serve` streams its path.
- Both bodies flow at once, over `moonbitlang/async`'s HTTP.

### `tide-cli help sessions`

A tool with `session` keeps its users' sessions: its login issues a short access token and a refresh token, any of its servers verifies the access token, and the refresh token is traded once for the next pair.

The capability needs a store, `db` or `postgres`, and `serve`: on Postgres every server behind the load balancer verifies, refreshes and revokes the sessions any of them issued ([serve](help:serve)).

#### Issuing

- How a user proves who they are (a password, a code sent to them, another service's token) is the tool's own login command, decided in its own decision record on auth. Once it has verified the user, it has the runtime issue the user a session and answers it, `{"user", "access", "access_expires", "refresh", "refresh_expires"}`, times in milliseconds since the epoch.
- The access token is signed (HMAC-SHA256) and lasts 15 minutes: a server verifies it with the key, then reads one row of the store, its user's last revoke. The refresh token is 32 random bytes; the store keeps only its SHA-256, never the token, and it lasts 30 days. The tool may set both lifetimes.
- The login is open: the tool lists its path among its authenticator's open commands, since its caller has no token yet.

#### The session command

The tool mounts the runtime's `session` command in its command tree and its `Request`, and has the runtime answer it:

- `session refresh --refresh <token>`, open: trades the token for a new pair, marking it used. The token used again is a stolen copy (RFC 9700): it is refused `refresh_reused`, and its whole chain, every refresh token since the login, the caller's newest too, is ended. Its user logs in again.
- `session logout --refresh <token>`, open, the token its proof: ends the session's chain.
- `session revoke --user <id>`: ends every session of the user, and refuses every access token issued to them up to now, on every server sharing the store. Who may revoke is `handle`'s to decide, from the caller's identity.
- Logout and revoke take `--dry-run` and are irreversible ([state](help:state)); a session issued answers `"undo": null`, since its undo, a logout, needs its refresh token, a secret no undo line carries.

Over HTTP each verb has its path, `POST /session/refresh`, `/session/logout` and `/session/revoke`, and its body is the tool's whole `Request` ([serve](help:serve)): the tool's own tag names `session`, and the session command's tag, `verb`, the subcommand, beside its flags, `--dry-run` as `"dry_run": <bool>`, false when left out. The path routes and authenticates; the body is the command `handle` takes. With the skeleton's `Request`, tagged `command`, the bodies are:

- refresh, sent with no `Authorization`, answering the shape the login does: `{"command": "session", "verb": "refresh", "refresh": "<token>"}`
- logout, sent with no `Authorization`: `{"command": "session", "verb": "logout", "refresh": "<token>", "dry_run": false}`
- revoke, sent with `Authorization: Bearer <access>`: `{"command": "session", "verb": "revoke", "user": "<id>", "dry_run": false}`

`<name> help openapi` describes them.

The session command answers, untagged, one of two: issued, `{"user", "access", "access_expires", "refresh", "refresh_expires", "changed": true, "undo": null, "irreversible"}`, for a refresh, and ended, `{"ended", "changed", "undo", "irreversible"}`, for a logout or revoke, `"ended": 0, "changed": false` and no `undo` or `irreversible` when it ended nothing. The tool's `Answer` holds that reply as one of its kinds, ahead of any kind that would read its JSON; a refusal answers the refused shape, as every command's does.

An access token is not revoked by a logout: it admits until it expires, at most its lifetime. A revoke moves its user's "not before" to now, and a server refuses every access token issued before it.

#### A client

A client, the tool's `remote` build or an app in another language, holds both tokens and keeps the session alive itself:

- On the wire, it sends each command to its path with its body, as "The session command" lists them.
- A client build takes the runtime's session command and its answers alone, with no store.
- It refreshes before `access_expires`, or on a call refused `credential_expired` and then sends that call again, once. It keeps the new refresh token at once: the old one is used up.
- One refresh at a time per session: two sent at once with the same token are a replay, and the second ends the whole chain, `refresh_reused`. A client with several calls in flight shares one refresh among them.
- A refresh refused `refresh_reused`, `bad_credential` (the session ended) or `credential_expired` (the refresh token is past its 30 days) is final: the client drops both tokens and sends its user to the login again.

#### Verifying

- The runtime's bearer authenticator is the tool's authenticator ([serve](help:serve)), given the tool's open commands, such as `/login`: its identity is the user an access token in `Authorization: Bearer <access>` names, and none for a caller of an open command. `/session/refresh` and `/session/logout` are open without being listed.
- A missing token is refused `no_credential`, an expired one `credential_expired`, and a forged, unknown-key or revoked one `bad_credential`, each 401.

#### Keys

- The signing keys come from the environment, `<NAME>_SESSION_KEYS`, out of the tool's secrets (its optokens profile): `<id>=<key>`, comma-separated, each key at least 32 random bytes in base64 (`openssl rand -base64 32`). Without it the sessions are refused `no_session_keys`; a malformed list `bad_session_keys`.
- The first key signs and every key verifies, the token naming its key's id. To rotate, put the new key first and keep the old after it until the access tokens it signed have expired, then drop it; every server gets the same list.

#### The store

- The session tables are the runtime's, migrated after the tool's own steps, their version kept in the table `runtime_config`: `session_refresh`, one row per refresh token, by hash, with its chain, user, expiry and whether it was used or ended, and `session_revoked`, each revoked user's "not before". Expired rows are dropped as sessions are issued.
- A refresh locks the token's row before it decides, so two servers given the same token at once rotate it once and see the second as the replay.

#### In MoonBit

`tide-cli add session` adds it to a tool with `db` and `serve` (else `needs_capability`): the runtime `session/`, every rule above but the login, left a stub refusing `no_login`.

- The access token is a JWT of `moonbitlang/x`'s `jwt`, the refresh token random bytes from core's `env.rand`, its hash `moonbitlang/x`'s `crypto`.

### `tide-cli help operators`

A tool with `operators` is run by its operators, the people of its back office and the AI they drive, through its client (`remote`, [serve](help:serve)): each holds a credential of their own with a role, each command declares the role it needs, every write is a row of an audit only ever appended to, and an irreversible command answers its plan before it runs.

The capability needs a store, `db` or `postgres`, and `serve`: the generator's `new --with operators` and `add operators` bring `serve`, and `db` when the tool has neither store. It is the runtime's part `operators`. Its credentials are an operator's, apart from the users' sessions ([sessions](help:sessions)): a tool may have both, and then its server's authenticator verifies either, an operator's credential first, a user dispatched as `user:<id>` with the least role.

#### Credentials and roles

- `operator issue --operator <name> --role <role> [--days 30]` issues one person a credential, `op_` and 32 random bytes; the store keeps only its SHA-256. The answer shows the token once.
- The roles are `reader`, `support` and `admin` unless the tool gives its own, least first: each admits every command the roles before it admit. A role the list lacks is refused `unknown_role`.
- `operator revoke --operator <name>` ends every credential of a person, on every server sharing the store; `operator list` lists them, never a token. A revoked credential is refused `bad_credential`, an expired one `credential_expired`.
- The `operator` command needs the tool's highest role. The first admin is issued in the process, on the host that holds the store: a local run is the operator `local:<login>`, with the highest role.

#### Each command's needs

- The tool's `Request` declares, for each of its commands, in one match that names every one, whether it reads, writes or is irreversible, and the least role that may call it; and gives an irreversible command's `--confirm` out. The runtime's `operator` command declares its own; the tool's match delegates to it.
- Every command runs through the runtime's dispatch, which takes the operator, the path and the request and calls `handle`: a role below the one the command needs is refused `role_needed` (403), naming the role it needs, before `handle` runs.
- The server's authenticator is the runtime's guard: its identity is the operator, `{name, role, ai_session}`, from the request's `X-Operator-Token`, or none for a caller of an open command, which the tool runs without dispatch. The call carries the command's path.

#### The audit

- Every call of a write, and every call that asks to reveal its personal fields (below), answered or refused, is one row of `operator_audit`: `{at, who, role, ai_session, command, request, answer, plan, revealed}`, the request's JSON without its `--confirm`, the answer's first 1024 bytes with its personal fields masked, the plan it answered or ran, and whether the answer was given whole. A read that does not reveal is not audited.
- The table refuses every update and delete (a trigger on each store, truncate too on Postgres): it is only ever appended to. A row that cannot be written is logged instead, one JSON line on stderr.
- `operator audit [--operator <name>] [--limit 100]` answers it, newest first.
- A request carries no secret: its audit row keeps it whole. A file it carries ([serve](help:serve), "Files") is kept as `{part, name, content_type, bytes}`, `bytes` its length, never its bytes; the plan of an irreversible command hashes the request so too. An answer's secret, a credential its caller is answered once, is marked in its schema, `"x-secret": true`, and its audit row keeps it `[redacted]`: `operator issue`'s `token` is so marked.

#### Irreversible commands: plan, then confirm

- `handle` takes a mode beside the request: plan answers what the command would do, as its `--dry-run` does, and changes nothing; run does it.
- Without `--confirm`, an irreversible command answers `{"plan": <its answer as a plan>, "plan_id": "plan_…", "plan_expires", "confirm": "--confirm <plan_id>", "changed": false}`. With `--confirm <plan-id>` beside the same arguments, the runtime plans it again and runs it only when the same operator, command, request and plan hold, within 5 minutes unless the tool says, once. A plan id starts with `plan_`, as a credential starts with `op_`, so `--confirm` never reads it as a flag. Otherwise it is refused: `no_plan` (404), `plan_used`, `plan_expired` or `plan_changed` (409), and nothing runs.
- A plan is compared as JSON: what the world would see done, never a time or anything else that changes between two plans of the same world. A plan that changed is one the operator has not read.
- The command takes the runtime's `--confirm` among its arguments and in its `Request`.

#### The client

- The client sends the operator's headers with every call: `X-Operator-Token` from `<NAME>_OPERATOR_TOKEN`, else that field of the optokens profile named after the tool (`optokens get <name> --field <NAME>_OPERATOR_TOKEN`), and `X-AI-Session` from `<NAME>_AI_SESSION`, the id of the AI session that runs it, which its audit row keeps.
- A tool whose secrets are in its project's profile, named otherwise (one profile per repo, the tool a binary in it), sends the same headers, the credential read from `optokens get <profile> --field <NAME>_OPERATOR_TOKEN`. The variable keeps the tool's name.
- A client build takes the runtime's `operator` command, its answers and the headers alone, with no store.

#### Personal fields

An answer read by the AI that drives a client leaves the server: its personal information goes to the model's maker, and abroad. So every personal field is masked unless revealed.

- A tool marks each field of its `Answer` types that holds personal information in its JSON Schema, `"x-personal": "<kind>"`, on the field or on a type of its own; `help openapi` shows the mark. The kinds: `phone` keeps its last 4 digits (`*******5678`), `email` the first character and the domain (`z***@example.com`), `name` its first character (`张**`); any other kind, `text` for free text among them, is replaced whole, `[redacted]`.
- The runtime's dispatch masks the answer of every command, by the marks of its `Answer` type, in any kind it could be, and an irreversible command's plan too, before it leaves. A mark on a field that is not text makes the answer `unredactable` (500), and nothing of it is sent.
- `--reveal`, a global argument of the tool's, sends `X-Reveal: true`: the fields come whole to a role that may reveal them, the tool's highest unless it says, and the call is a row of the audit, `revealed` true. A role below it is refused `reveal_forbidden` (403), and that call is a row too.

#### The models that may drive a client

- A server whose operators may only reach some models (one in China admits only the models registered there) lists them in `<NAME>_AI_MODELS`, comma-separated, or in its code. A client then declares its model, `X-AI-Model` from `<NAME>_AI_MODEL`, which the operator's headers carry; one not listed, or none declared, is refused `model_not_allowed` (403) before any command runs. With no list, any model is admitted.

#### In MoonBit

`tide-cli add operators` adds it to a tool with `db` and `serve`: the runtime `operators/`. Beside `session`, users run only their own commands.

- Each command's needs are one exhaustive `match` over the tool's `Request`, which `moon check --deny-warn` fails without an arm for every command.
- A personal field is typed `Personal` in the tool's code.

### `tide-cli help support`

A tool with `support` answers its users: a user sends feedback from the app, with screenshots and diagnostics, which opens a ticket; the operators read, reply to and close tickets; a reply lands in the user's inbox, beside the tool's own system messages, and the tool pushes it to their devices.

The capability needs a store, `db` or `postgres`, `session`, whose users send feedback and own an inbox, and `operators`, who answer: the generator's `new --with support` and `add support` bring them, with `serve`, and `db` when the tool has neither store. It is the runtime's part `support`. This topic is the contract of every client of it, an app in another language among them: `<name> help openapi` derives the same paths, bodies and answers from the runtime's types.

#### The command

The tool mounts the runtime's `support` command in its command tree; the binary reads it, with its files, into the tool's `Request`, within the limits below, and `handle` has the runtime answer it, given who calls and the mode ([operators](help:operators)). The tool's `Answer` holds the runtime's reply ahead of any kind that would read its JSON; the tool's declaration of each command's needs delegates to the runtime's for `support`.

Who calls is one of three, from the tool's caller: a user, for a user's session; an operator, for an operator's credential or a local run; anyone, for an open command. A user is dispatched as an operator of the least role ([operators](help:operators)), so the role admits them, and the runtime refuses what is not theirs: `forbidden`.

#### Paths, bodies and answers

Each verb is `POST /support/<verb>`. Its body is the tool's whole `Request`: the tool's own tag names `support`, and the support command's tag, `verb`, the subcommand, beside its flags. With the skeleton's `Request`, tagged `command`:

- `/support/feedback`, a user's: `multipart/form-data`, the part `request` `{"command": "support", "verb": "feedback", "text": "<text>", "screenshot": ["screenshot", …], "diagnostics": "diagnostics"}`, each file the name of its part, and a part `screenshot` for each screenshot, in order, and one part `diagnostics`, each with its `filename` and `Content-Type` ([serve](help:serve), "Files"); `screenshot` and `diagnostics` are left out when there are none. It answers `{"submitted": <ticket>, "attachments": <n>, "changed": true, "undo": null, "irreversible"}`.
- `/support/inbox`: `{"command": "support", "verb": "inbox"}`, a user's own, or `"user": "<id>"` beside it, an operator's to give. It answers `{"messages": [{"id", "kind", "ticket", "text", "at", "read"}], "unread": <n>}`, oldest first: `kind` is `reply`, support's reply to the ticket `ticket`, or `system`, the tool's own, `ticket` null; `read` whether its user marked it; `unread` how many are not.
- `/support/read`, a user's: `{"command": "support", "verb": "read", "message": <id>, "dry_run": false}`. It answers `{"read": <id>, "changed": true, "undo": null, "irreversible"}`, or `{"read": <id>, "changed": false}` when it was read before. A message not in the caller's inbox is refused `no_message` (404).
- `/support/tickets`, an operator's, the role `reader`: `{"command": "support", "verb": "tickets", "state": "open", "user": "<id>", "limit": 100}`, each filter left out for any. It answers `{"tickets": [{"id", "user", "state", "text", "attachments", "replies", "at"}]}`, newest first, `state` `open`, `answered` or `closed`.
- `/support/show`, an operator's, `reader`: `{"command": "support", "verb": "show", "ticket": <id>}`. It answers `{"ticket": {"id", "user", "state", "text", "at", "closed", "attachments": [{"id", "kind", "name", "content_type", "bytes"}], "replies": [{"message", "text", "at", "read"}]}}`, `kind` `screenshot` or `diagnostics`.
- `/support/attachment`, an operator's, `reader`: `{"command": "support", "verb": "attachment", "attachment": <id>}`. It answers `{"ticket", "attachment": {…}, "base64"}`, the file's bytes in base64.
- `/support/reply`, an operator's, `support`, irreversible: `{"command": "support", "verb": "reply", "ticket": <id>, "text": "<reply>"}`, and `"confirm": "<plan_id>"` to send it. Without it, it answers the plan, `{"plan": {"replied": <ticket>, "user", "text", "changed": true, "undo": null, "irreversible"}, "plan_id", "plan_expires", "confirm", "changed": false}`, and sends nothing; with it, the plan's answer ([operators](help:operators), "Irreversible commands").
- `/support/close`, an operator's, `support`: `{"command": "support", "verb": "close", "ticket": <id>, "dry_run": false}`. It answers `{"closed": <ticket>, "changed": true, "undo": null, "irreversible"}`, or `{"closed": <ticket>, "changed": false}` when it was closed.

Times are milliseconds since the epoch. A user sends with `Authorization: Bearer <access>` ([sessions](help:sessions)), an operator with `X-Operator-Token` ([operators](help:operators)). A ticket of no such id is refused `no_ticket`, an attachment `no_attachment` (404); an operator's inbox without `user`, `no_user` (400).

#### Limits

- The text of feedback and of a reply is trimmed and at most 4000 characters: none is `empty_text`, more `text_too_long`. At most 5 screenshots, each `image/…`, and one diagnostics file of any type, each at most 8 MiB: `too_many_screenshots`, `not_an_image`, `too_large` (413).
- They are the runtime's limits, which a constant of the tool's core may lower, each of them, never raise. The binary reads files with them, the server is held to them, and the tool's API takes them, the file's size and the number of screenshots, so a server refuses a sixth part `screenshot` `bad_request` and bounds the body by every part.

#### Tickets and the inbox

- A ticket is `open` until support replies, `answered` once it has, and `closed` once `close` closed it; a reply to a closed ticket still reaches its user and leaves it closed. Feedback is never withdrawn, and a ticket never opened again: the user's next feedback opens another.
- The inbox and its unread state are the backend's, so every device of the user reads the same. The tool may put a message of its own, `kind` `system`, such as a renewal's reminder, beside support's replies; it pushes nothing.
- A tool that deletes a user's account deletes their support with it, by the runtime's call for it, never by naming its tables: `Support::delete_user` deletes the user's tickets, those tickets' files and their inbox in one transaction, and answers how many of each; `Support::delete_user_in` does the same with the tool's own transaction, the one that deletes the rest of the account, and goes with its commit or rollback. On Postgres the tool begins that transaction on the client itself (`BEGIN`), since a `postgres::Transaction` lends no client.
- Feedback is not a row of the audit, as a refresh is not: its request holds what the user gave and their files, which a row would keep whole. A mark read, a reply and a close are.

#### Replies are pushed by the tool

The runtime has no push. The tool gives it a push of its own, which a confirmed reply calls once, inside the reply's transaction, before it commits, with the store's connection in that transaction, SQLite's or Postgres's: the push queues with it in the tool's own table, so a push is queued if and only if its reply is. Its refusal rolls the reply back, and the reply answers it. A plan never calls it. The tool sends what it queued after the commit, its own job.

#### Personal fields

What the user gave is personal ([operators](help:operators), "Personal fields"): a ticket's `text`, each attachment's `name` and an attachment's `base64` are marked `text`, and an operator reads them `[redacted]` unless `--reveal` by a role that may. What support wrote, a reply's text and its plan, is never masked: the person reads a reply whole before confirming it.

#### The store

The support tables are the runtime's, migrated after the tool's own steps, their version kept in `runtime_config`: `support_ticket`, `support_attachment`, the files' bytes beside their ticket, and `support_message`, the inbox.

#### In MoonBit

`tide-cli add support` adds it to a tool with `db`, `serve`, `session` ([sessions](help:sessions)) and `operators` ([operators](help:operators)): the runtime `support/`, every rule above but the push sender, the tool's own.

### `tide-cli help converge`

A target (a machine, an account, a repository, a tenant, a device) is brought to a wanted state by listing every condition for it to work, reading each from the target, and putting right only what is missing. Such a command is right from any starting state, and run again changes nothing that is right already. Its opposite is a sequence of steps, which breaks in the middle and cannot say what already holds.

#### When it fits

- Setting up, installing, configuring, provisioning, pairing, granting, onboarding, repairing, or answering "why does this not work".
- Each condition can be read back from the target, may be met in part before the tool comes, and may change behind its back.

It does not fit, and a plain write or a [job](help:jobs) does, where:

- a condition cannot be read back: nothing tells done from not done, so the second run does it twice;
- a step cannot be repeated: killed before its answer, it is done again;
- a fixed order is itself the business rule (an approval, then a payment): conditions say what holds, never what happened.

`doctor` is about the tool and its host; `check` is about a target. A tool may build its `doctor` on such a list too, its host the target.

#### The conditions

Declared once, in the pure package: for each its name and what holds; those it comes after, which must hold before it can be known; whether the target is well without it; what puts it right; and who does.

- **The tool, by itself**: safe to repeat, and taken back by its own command.
- **The tool, with consent**: what spends money or is seen outside. The declaration says why.
- **The tool, with consent, for good**: what cannot be undone. The declaration says why, and the answer says it in `irreversible`.
- **Only a person**: the declaration says the exact thing to do.

A condition is what holds ("the key is known to the server"), never the step ("upload the key"). One that costs a look at the target is worth it: a condition assumed is the one that broke.

#### Reading

- State is read from the target, never remembered from the step that ran: after an action the target is read again, and that reading is the answer.
- A condition is `ok`, `missing` or `unknown`. Unknown is never told as missing: it names what it waits for, a condition before it, or the target itself when it could not be read.
- A connection lost midway keeps what was found; the next run goes on from what it reads.

#### Putting right

- `check <target>` observes and changes nothing. `apply <target>` observes, puts right what is missing, and observes again, until all is well or only a person can go on.
- `apply --dry-run` answers the plan: what is missing, what it would do, what needs consent, what a person does.
- Consent is given by name for what the plan lists, `--consent <condition>`, and covers nothing else.
- A condition that cannot be put right keeps its reason, and those that do not come after it are gone on with. Each is tried once a run.
- What only a person can do is answered with the exact thing to do, an exit code of its own, and the same command to run after it. `--wait <seconds>` keeps looking until it is done.
- `undo` holds the lines for what this run changed, the last first, and only that ([state](help:state)).

#### In MoonBit

`tide-cli add converge` adds the capability to a tool `tide-cli new` made: the runtime `converge/`, the loop and its answers, with its tests; the commands `check`, `apply` and `revert`; and an example of five conditions, for the tool's own to replace, in files that are the tool's from the start:

- `core/conditions.mbt`: the enum `Condition`, one variant each. `@help.Table` gives its name and what holds; `@converge.Condition` gives `after`, the variants it comes after, each declared before it, and `rule`, who puts it right (`Tool`, `Consent(why)`, `Final(why)` or `Person`), what that does, `{target}` standing for the target, and whether it is optional. `@converge.faults` says what is wrong with a list.
- `service/conditions.mbt`: the effects, three functions of a target and a condition. `observe` answers `Holds` or `Lacks(why)` and raises when it cannot read; `put_right` is safe to repeat; `take_back` undoes that and raises where the target holds something else by now. `raise @converge.Cannot("…")` words the reason. Each is one `match`, so a condition without an arm fails the gate.
- `service/conditions_wbtest.mbt`: from every combination of conditions the same end, a run killed after each action finished by the next, and a `check` and a dry run that write nothing. Keep them for the tool's own conditions: they read the list.

The loop is the runtime's, never written in a tool. What it does next is one function, proved: only a condition read as missing, that the tool may put right, once all it comes after hold.

- An `apply` ends `well` 0, `needs_consent` 38, `needs_person` 39 or `unmet` 40, in its answer's `end` and its exit code; `check` and a dry run exit 0 whatever they find.
- With `serve`, the target is reached from the server. With `operators`, `check` takes a viewer, `apply` and `revert` an admin.
- `check`, `apply` and `revert` are the example's names too: a tool whose words are others (`pair`, `unpair`) renames them in its manual, its `Request` and the lines the runtime writes, `@converge.Line`'s.

### `tide-cli help alignment`

A tool is kept aligned with these rules by its generator, the tool that writes a tool's skeleton in its language: it reads a tool's repository and answers how it has drifted, each drift with its fix.

- The generator's `doctor` reads any tool's repository and answers its drift from the current rules, each finding with its rule and its fix: from its tool file and the skeleton's headers where the generator's `new` made the tool, from the repository alone where it was made by hand.
- A deliberate departure is declared in the tool's tool file, a `[[departure]]` with `rule`, the code `doctor` names, and `adr`, the path of the decision record that decides it, which must exist. A declared departure is no drift. One only written in a decision record's prose is drift: prose cannot be checked.

  ```toml
  # The tool only reads: its `changed` says a watched page differs, not that it wrote.
  [[departure]]
  rule = "state"
  adr = "docs/adr/0007-changed-is-what-a-read-found.md"
  ```

  A departure silences every finding of its rule, later ones included, not only the one it was written for. Its decision record holds:

  - the rule departed from, by its code;
  - what the tool does instead, and why;
  - the options considered, keeping the rule among them, and why each was not taken;
  - what else goes quiet: the rule's other findings, which `doctor` no longer answers here (above, those on the first write the tool gains);
  - how to undo it: what to change so the tool keeps the rule, then delete the `[[departure]]`.

- Of [state](help:state)'s rules for writes, `doctor` reads one part from the source, `state`: a tool whose sources (its tests aside) answer `changed`, a boolean field or key so named, writes, but not where the source shows the key's value to be a number (a count and no write's answer), binds it to no boolean, or takes it from a field that the tool's sources declare, in any package, and never as a boolean, nor where the field is a row's, a type the sources hold only as the element of another answer's list (it tells of the thing listed), and then some source must build an `undo` or an `irreversible`, and some command take `--dry-run`. It reads the tool whole, not each write: it does not see a write that answers no `undo` beside one that does, a write that answers `changed` only in its rows, nor whether an `undo` puts the world back, a write is idempotent and whole, or an `undo` line carries a secret. Those the tool's tests hold.
- What a write appends to the store's changes ([database](help:database)) is held by `doctor`, not by a type: the store hands a tool its driver's connection, whose transactions commit and whose statements commit alone, so no type of the runtime's can refuse a write that skips the call. `doctor` reads it from the source, `changes`: in a tool with a store, each function, its tests aside, that commits a transaction must append in it, else it is drift naming its file, line and function, with the fix. A function appends too when it calls a function of its package that appends, itself or through such a call. It does not see a write that commits outside a transaction.
- The generator's `next --all` answers the same drift as tasks, in the form factorium's idle runs file (as `slimfit`, `truefit` and `docfit next --all` do): one per drift that lands alone, the skeleton's as one. The generator never files an issue itself.
- Each file the generator's `new` writes, but the tool file, is headed by one comment line that names the generator, the skeleton's version and the hash of what it holds, and says in one sentence that the generator's `upgrade` rewrites the file while the hash matches the rest of it and that deleting the line keeps the tool's edits. No generator writes "do not edit" on a file of its skeleton: a tool may edit any of them, by deleting the line first. While the file holds that hash, it is the skeleton's. To make it the tool's own, delete the line; edited under the line, it is neither, and `doctor` says so, its fix the two ways out: delete the line to keep the edits, or take the skeleton's back. A file the generator rebuilds from a source the tool owns (a plan, a model) is no file of the skeleton, and its header says what to change instead. The Postgres script ([database](help:database)) is never the tool's own when only its manifest's take of the runtime's `cluster` keeps it, `postgres` unchosen: unheaded, it is a hand copy that nothing keeps at the tool's pin, and `doctor` says so, `upgrade` writing it headed. The hash is no content: one whose rest is what this generator writes, at its pins or at the pins the tool holds, or what the tool's older skeleton wrote at those pins where this machine holds its templates, is the skeleton's whatever its header's hash, so a pin set by hand under the header is the generator's `upgrade`'s to rewrite, header and all, not an edit. A tool made by hand, no `skeleton` in its tool file, has the files it keeps headed (and an unheaded Postgres script its `cluster` alone keeps) read the same way: stale or edited, `doctor` says so, its fix what the generator's `new` writes there, since `upgrade` writes nothing for it; a file it lacks or keeps unheaded is its own affair.
- The generator's `upgrade`, with `--dry-run` to only say what it would do, rewrites whole each file still the skeleton's, as this generator writes it, the help library and the runtime pinned to its commit, and, if it wrote any, records the skeleton's version in the tool file. A file whose rest under its header is what this generator writes is current whatever skeleton its header names: a raise that changes only what the tool lacks, a template of another capability, is neither a `doctor` finding nor a write. What the tool's own files need, it only reports: a root manifest of the tool's own that lacks a dependency the skeleton's member manifests take from the workspace is a finding naming the line to add, as the skeleton's root writes it, and `doctor` answers the same, `workspace_dependency`, on a tree already so. A member manifest still the skeleton's that this skeleton writes without a dependency a source of the tool's own in its package still uses is written all the same, as every file of the skeleton's is, and is a finding naming the manifest, the dependency and those sources, `dropped_dependency` in `doctor`: drop the uses, or make the manifest the tool's own and keep the dependency there.
- The generator's `add <capability>` is `upgrade` with one more capability chosen ([capabilities](help:capabilities)): on a tool whose files are all still the skeleton's, it writes what `new --with` them all writes.

#### In MoonBit

The generator is tide-cli: `tide-cli doctor`, `next --all --json`, `upgrade` and `add`. The tool file is `tide-cli.toml`, and each file of the skeleton is headed, in its comment, `tide-cli skeleton <version>, <hash>: tide-cli upgrade rewrites this file while the hash matches the rest of it; delete this line to keep your edits.` A file headed as tide-cli wrote it before, `generated by tide-cli, …`, is read the same way, and `upgrade` rewrites it with this header while its hash holds. `new` takes no `--with`: a capability is added by `tide-cli add`.

- Which skeleton is current: this tide-cli's is skeleton 55, and `tide-cli --help` of any installed release (`tide-cli --version`) names the one it writes. The skeleton has a version of its own, raised when what it writes changes, so a release may leave it as it was.
- Which skeleton a tool is on: `skeleton` in its `tide-cli.toml`, that of the `new`, `add` or `upgrade` that last wrote there. For what a tool has landed, whatever its checkout holds, read it from the branch: `git -C <repo> show origin/proving:tide-cli.toml` after a `git fetch` (`origin/proving` where factorium lands its work, else its default branch). A lower number alone is no drift: `tide-cli doctor --dir <repo>` answers which files are, and `tide-cli upgrade --dry-run --dir <repo>` what it would write, changing nothing.
- `tide-cli doctor --help` lists the rules it reads. It reads neither `state` nor `changes` yet, nor a `[[departure]]`: until it does, a departure is answered by its finding.
- Not read yet, and checked by hand meanwhile: a public function of a pure package that `moon prove` can read and has no contract; a pure package doing I/O; a write with no `undo` or `--dry-run`.

### `tide-cli help every-tool`

Every tool has a `doctor`, a command that changes nothing, and a stamped `--version`.

- `doctor`: reads everything, changes nothing, names the fix of each finding.
- A command that says what would happen and changes nothing.
- `--version` stamped when it is built: `1.2.3` for a release, otherwise `1.2.3+<commits>.g<commit>[.dirty]`.

#### In MoonBit

- `--version` is stamped by a pre-build of the binary's package, which writes the version from `moon.mod` and `git rev-parse` into a generated `.mbt`.

### `tide-cli help tests`

A tool is tested by running its real binary against stand-ins for the CLIs it runs.

Test on every change, and before anything else when something is reported broken: then the diagnosis loop comes first ([diagnose](help:diagnose)).

#### Where tests go

- A test crosses the seam a caller crosses: a pure package's public functions, or the binary's arguments, stdout and exit code. One that reaches a private part, or breaks on a refactor that kept behaviour, tests past the interface: move it to the seam.
- Run the real binary, the one built for the test, as a process; assert its JSON and its exit code.
- An expected value comes from outside the code: a literal worked by hand, the spec's example, the other CLI's real output. A property test states a property (a round trip, an order, a bound); one that recomputes the answer the code's way passes by construction.
- A refusal has a test asserting its fix; a write, one that runs it twice, one that kills it midway, and, where it locks, one of many processes at once.
- With `serve` the gate runs the binary's tests twice: in the process, and against one server on one store, in parallel ([serve](help:serve)). So no test counts on a store of its own: it writes values no other test writes, and reads back the ids it was answered, never ids from 1 or an empty list. That server, and each command the gate runs to issue the tests' credentials, runs with `HOME` an empty directory of the gate's own, so nothing installed for whoever runs the gate (a LaunchAgent, a config file) reaches its answers.
- Where the tool can check something of its own repo (its README), the gate runs it there.

#### Stand-ins

- Stand in for each external CLI with a program of the tool's repository placed first on `PATH` (or a script, where the tool's siblings use one). Its state is one JSON file; it records calls and injects failures.
- Stand-ins and real code share the same constants.
- Run under `env_clear` with only its own directory on `PATH`, a script stand-in has no coreutils: it reads stdin with the shell's `read`, or the test adds `/bin`.
- That stand-in, a temp directory, and the clock and seed passed in are the only fakes; a package of your own runs as it is.
- A stand-in is as awkward as the real system where the tool depends on it: unique ids, pages, an order its docs do not promise. What the tool relies on (an order, a filter) it does itself in a pure package, and the stand-in serves out of order to prove it.
- A stand-in for a metered system (a budget of requests an hour or a day, reads, writes, money) carries a table of what each call costs, measured on the real system, in one place the tests and the docs both read, and sums what each run spends. Each command's test asserts what it spent beside the calls it made, and a test writes the repo's `docs/budget.md` (command, calls, each cost) and fails when the file differs, so the gate fails a change that spends more without the table saying so. A batch call the real system offers is used, and its row shows it.

#### Fixtures

- A fixture that is itself a project of the build tool stands alone, its dependencies locked, and runs from a copy under the system's temp dir, its build output there too: in the source tree it joins the enclosing project and leaves build output, and under the build directory a walker honouring `.gitignore` never sees it.
- A fixture git repo inside the source tree finds the enclosing repo and the user's config: its test sets `GIT_CEILING_DIRECTORIES` to the fixture's parent, `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`.

#### Red, green, refactor

- One behaviour per cycle, a tracer bullet: one failing test at one seam, the least code that passes it, then the next. Tests written all ahead test a shape you imagined.
- Red is seen, not assumed: run it and read it fail on its own assertion, not on a compile error or a missing stand-in. Where the test or check already exists, break the code or its input once (a constant, a format width, a scratch copy of a file it reads) and watch that one go red, naming what you broke. In a pure package the red may be a refinement the prover refuses ([the prover](help:prove)).
- Refactor only on green, with the tests as they are; the gate runs after.

#### In MoonBit

- `moon test --target native` runs them: a blackbox test of a package's public functions in a `_test.mbt` file, a whitebox test in a `_wbtest.mbt` file.
- Run one file by its path, `moon test --target native core/core_test.mbt`, and one test by adding `-f '<name>'`, a glob over the test's whole name, never a file's.
- A run that matches no test prints `Total tests: 0, passed: 0, failed: 0.` and exits 0: a red or a green counts only with its number of tests read.
- The real binary is the one `moon build --target native cmd/main` builds: its path ends the line of stdout that ends in `main.exe`. An `async test` runs it with `@process.run(exe, args, stdout=Collect, stderr=Collect)`, which does not raise on a non-zero exit, and reads `exit_code`, `stdout_text()` and `stderr_text()`. `cmd/main/main_wbtest.mbt`, which `tide-cli new` writes, has both as `binary()` and `run(args)`. The binary itself exits non-zero with `@env.exit(code)`.
- Prefer `assert_eq` for a stable result; an `inspect` snapshot is refreshed by `moon test --update`, so read its diff as you would code. A property test is a `@quickcheck` property.
- A stand-in may be a package of the module built as an executable. A test's scratch directory is `@scratch.with_dir`'s, never a bare `@fs.tmpdir`, which nothing removes ([gate](help:gate)).
- `help/` and `output/` are tide-cli's own packages, copied without tests: tide-cli's gate tests them, in its `help/help_test.mbt`, `rules/` and the tests of its binary. The tool's `slimfit` mutates the copies too, the parts the tool does not use yet among them (`help/request.mbt`, until a command declares a field). A mutant that survives there is killed by a test file of the tool's own in that package, such as `help/request_test.mbt`, through the package's public functions (`help/pkg.generated.mbti`, which `moon info` writes): `upgrade` and `doctor` leave a file the skeleton does not write alone. Never edit the headed file, which ends its upgrades, nor loosen `survived_mutants` because the code is the skeleton's.
- slimfit's coverage counts only what runs in a test's own process, and the tests `tide-cli new` writes in `cmd/main/main_wbtest.mbt` run the built binary: so a tool's `slimfit` reports `help/parse.mbt` and the dispatch of `cmd/main/main.mbt` uncovered ("runs in no test's own process"), though every run of the binary parses. `help/parse.mbt` is the copied library's: tide-cli's gate tests it in process, in its own `help/help_test.mbt`, on a tool of its own, never the tool's commands. What the tool's copy decides is the tool's own commands' parsing: assert it in process in `cmd/main/main_wbtest.mbt`, by `manual().parse([...])` (the `fn manual()` of `cmd/main/main.mbt`), answering `Run(<the command>, <its matches>)`, `Refused(<why>)` or `Answer(<a page>)` (`Parsed` in `help/pkg.generated.mbti`): an unknown command and an argument the command does not take refused, each option and positional read. `main`'s dispatch, from a `Run` to a `Request` and its answer printed, runs only in the binary. For it, and for parsing a test that runs the binary already asserts (a command's answer, a refusal's exit code), `slimfit keep <file>:<start>-<end> --reason "run through the built program by <that test>"` instead, naming each such test. Never copy tide-cli's `help/help_test.mbt` into the tool: it tests tide-cli's library on commands the tool does not have.
- An uncovered span in the copied library's other files (`help/help.mbt`, `help/markdown.mbt`, `help/request.mbt`, `help/words.mbt`) or in `output/output.mbt` is answered by whether the tool uses it, never by deleting it:
  - Used, and run by a test through the built program (a page of the manual, the answer on stdout): `slimfit keep` it, naming that test of the tool's, as for `main`'s dispatch.
  - Used, and run by no test: a test of the tool's own asserts what it decides.
  - Not used (topics in a tool with none, `Help::paths` without `serve`, a fault of `check` its manual never has): `slimfit keep <file>:<start>-<end> --reason "tide-cli's library, copied and never edited here; <tool> does not use this part: <what it lacks>"`. That is the whole reason: the reason names no test of tide-cli's, so there is none to look up. A span tide-cli's own tests leave unrun is a task of tide-cli's `slimfit`, not of the tool's.
  - An `upgrade` that moves a kept span's lines brings its task back: keep it again with the same reason, still true.
- What runs at once (two processes on one store, a lease) is simulated and modelled under truefit: `truefit sim --help` and `truefit model --help` hold the form of each, its `truefit.toml` and its trace. In MoonBit the simulation is an executable package that takes the seed as its argument, `moon run --target native sim -- <seed>`, and runs the tool's own code against a stand-in store.
- In a pure package the red may be a contract `moon prove` refuses ([prove](help:prove)).

### `tide-cli help diagnose`

When a tool is reported broken, build the loop before any theory: one command that goes red on the symptom.

- First one command, already run, that goes red on the symptom as reported (its JSON key, its exit code, a stand-in's recorded call), the same each run, in seconds, unattended: a failing test, the binary on a fixture input, a property test, or `git bisect run` when it once worked. Reading source for a cause before that command exists is the failure the loop prevents.
- A failure that comes and goes: pin the clock and seed passed in, loop it, run it in parallel, until it goes red often enough to chase. With no loop after trying, say so, naming what you tried.
- Minimise: cut the input, the flags and the stand-in's state one at a time, rerunning the loop after each cut, until every part left is needed for red; for a property, its test's shrinking does it.
- Rank three to five causes, each with what it predicts, and test them in order, one change at a time. A probe writes to stderr under one tag, never to stdout, whose one JSON object it would break.
- The minimised repro becomes the regression test at the seam where the bug happens, red before the fix and green after; then the first loop runs again. Where no seam reaches it, that is the finding: the change says so, never a test faked nearby.
- Done when the first loop is green, the regression test is in, a search for the probe's tag finds nothing, and the change names the cause found.

#### In MoonBit

- A property test is a `@quickcheck` property.
- Stdout holds that one JSON object with `--json` alone: without it a probe there would be read as the answer's words.

### `tide-cli help gate`

One `gate.sh` is the definition of "may land", the same wherever it runs.

In a private repository, that is only the machine the change is made on. It runs the formatter's check, the prover ([the prover](help:prove)), the language's checks with every warning an error, for a released tool the release's check, which builds the all-in-one build for each platform it ships, then the fits: `docfit check`, `truefit check`, `truefit model` once `truefit.toml` declares a model (before that it refuses: no model) where the host has no promotion stage (below), and `slimfit check`, which runs the tests and holds them to its baseline; and, where the test runner leaves them out, the documentation's examples, as a step of their own. It trusts nobody's `PATH`.

- `truefit check` is truefit's one step in the gate, in place of `truefit contract` and `truefit promise`, never beside them: every tie truefit judges without the real system, in one run (`truefit check --help`). A stand-in goes in `tests/standins/` (or a member package's `tests/standins/`), where truefit looks unasked; one kept elsewhere is found once `truefit.toml`'s `[contract] standins` names its directory. A stand-in found that no `[[standin]]` declares, or a promise of the decisions no test keeps, fails the gate; a new tool with neither passes. What needs the real system (a real program's run, a model, a simulation) is never this step's: `truefit next --all` names what it owes, at idle. The command `[promises] tests` runs fails when the suite does not build: a pipe whose last command is the filter (`sed`) hides that failure behind an empty list. The gate refuses a truefit older than the first release with `check`, naming the upgrade, and never runs an older step in its place; a CI that installs the fits from a pinned tap commit moves that commit.
- A model of the design (TLA+, with a kill or a crash as an action of its own, and the accept and reject traces that back it) is truefit's to say how to write: `truefit --help`, its models and their worked example. It is checked by `truefit model`, which reruns its committed traces too. Where the host has a promotion stage, the script `factorium.toml`'s `[gate] slow` names, `truefit model` runs there and not in `gate.sh`: it takes minutes and guards the base, not each landing; with no `[gate] slow` naming a script, or no `factorium.toml`, `gate.sh` runs it: the skeleton's `gate.sh` reads both files as it runs and runs `truefit model` where `truefit.toml` declares a `[[model]]` and no such script does, so it is never edited for it. Its record, `.truefit/models/*.json`, is rewritten by each run, so `[gate] regenerated` lists it, wherever it runs; a repo whose gate runs `truefit sim` lists `.truefit/sim.reached.json` beside it (`truefit --help`, "Its files"). A declared model that neither stage runs, or a record `regenerated` leaves out, is drift, `model` ([alignment](help:alignment)).
- The prover runs alone, before the tests: beside them it shares the cores, and its time measures them.
- The prover runs with the same flags by hand as in the gate, so a run by hand checks what the gate checks: a solver query past its time limit fails the gate naming its function, every slow one is named in one run, and the slowest are reported. No limit on the whole run: one cut short names nothing.
- Where a host runs the gate under a time limit (factorium's `fast_limit`), the limit is about twice what the gate takes cold, and never under 600 seconds: twice a gate of a few seconds is a limit one slow download breaks. Cold is every build directory empty, the prover's too, and the package cache filled: a download times the network, and the floor leaves it room. The run is timed the way that host times a gate (under `factorium worker exclusive`) at the load its gates run at; the load and the times measured are written beside it, the load with its unit: factorium's `load` is the load average in % of the cores, `uptime`'s the bare average, so 27 on 18 cores is factorium's 150. The limit also covers, with room to spare, the slowest gate of the checkout's recent landings, where it has any (`factorium issue show <checkout> <n> --steps`, `ran_ms` of each of `landings`' `gates`): one cold run can be faster than an ordinary landing. A limit timed on a quiet host is outgrown once gates run side by side: every step grows with the load.

#### In MoonBit

`gate.sh` first sources `scripts/moon-path`, which names the toolchain: MoonBit's default channel's newest, found or installed beside any other, and the gate fails unless it prints exactly the pair the channel names ([release](help:release) under the toolchain). The gate prints that pair, and every step runs on it. Then, all for the native target: `moon fmt --check`, `moon check --deny-warn`, `scripts/posix-only.sh` (below), `moon prove`, `slimfit check` in place of `moon test` (its MoonBit suite's `setup` in `slimfit.toml` sources `scripts/moon-path` before each of its commands, so slimfit started outside the gate, by hand or for a promotion's mutants, builds and tests on that same pair, not the first `moon` on `PATH`), given a scratch directory of the gate's own, then a check that the tests left nothing in it (`scripts/scratch-left.sh`), every process its run started ended as it ends (`scripts/procs-left.sh`), `packaging/release.sh dry`, the build the tool's `[cut]` releases ([release](help:release)), then `moon build --release`, reusing its binary; then `docfit check`, and `truefit check` after a check that `truefit --version` is 0.1.44 or newer, which refuses an older one naming the upgrade.

- A test's scratch directory is made by `@scratch.with_dir(name, body)`, which removes it with all it holds when `body` returns, raises or is cancelled; one that outlives a block (a bench its tests share) by `@scratch.dir(name)`, removed by `@scratch.remove`. Each is `~/.cache/<tool>-scratch/<tool>-<name>.<pid>.<random>`, under `$XDG_CACHE_HOME` in place of `~/.cache` where that is set (on Windows, in the user's own temporary directory): the prefix is the one line `pub let prefix` of `scratch/scratch.mbt`, tide-cli's own package copied with the tool's name. That directory is the tool's own and holds nothing else. Not `/tmp`, where `@fs.tmpdir` puts one on macOS whatever `$TMPDIR` says: every program shares it and the system never removes one, so a suite that leaves one a run fills the disk. Nor `$TMPDIR`: macOS's `dsymutil` reads each directory above what it links whole, and with the 850,000 entries other programs had left there a link took 1.5 to 3.7 s, against 0.04 s in a directory of its own. The gate makes its tests a directory of its own there, `<tool>-gate.<pid>.<random>`, the pid the gate's, and exports it as `TIDE_CLI_SCRATCH`, where the package then makes theirs. After `slimfit check` it fails naming each entry in it whose maker, the pid in its name, has ended; what a run beside it left, killed, is not in it and not counted. A name that states no pid is none of these, never listed or removed. A test that is killed runs no `defer`, and a gate ended by SIGKILL no trap, so the gate also removes each whose maker has ended (`scripts/scratch-left.sh sweep`, naming it on stderr): before its tests, what earlier runs left, and as it ends, green, red or by SIGHUP, SIGINT or SIGTERM, its own directory whole and what any other run left by then. The sweep renames them all out of there into `_build/scratch-left` before it removes any, as a limit's SIGKILL comes 2 s after its SIGTERM; what one cut short left there, the next removes. A directory a killed test left without permission to write it (its `chmod` undone only in a `defer`) it gives that permission first, following no symlink; before skeleton 49 such a one failed every gate that met it.
- The gate ends every process its run started before it returns, green, red or ended by a signal (`scripts/procs-left.sh`, from skeleton 36): each whose environment holds the gate's `TIDE_CLI_SCRATCH`, the gate's descendants and theirs by parent, and each orphan whose command names the checkout, all stopped, then killed, listed again until none is left. A gate ended by SIGKILL runs no trap, so a watcher in a session of its own does the same every 0.25 s for 5 s after the gate ends. factorium ends a gate by TERM, 2 s, KILL to its session, which misses what left it: a test's helper started with `setsid`, a build tool's compilers in process groups of their own (Swift Build), and what they started meanwhile. Those wrote into a landing's worktree 19 s after factorium removed it (tide-xcode, 2026-12-18). After `./gate.sh` returns, and after its session is ended so, none of them runs. A tool that wrote its own such step takes the skeleton's `gate.sh` back by `tide-cli upgrade`, its own script dropped.
- The gate fails on each POSIX-only header a C stub includes and each POSIX-only function it calls (`<sys/wait.h>`, `<spawn.h>`, `<unistd.h>`, `waitpid`, `fork`, `posix_spawn`, …) outside a block Windows' build skips, naming its file, its line and the fix (`scripts/posix-only.sh`, from skeleton 41): the release builds the tool for Windows, which no host here does before a cut, and three tools met it only there (trot-cli#66, simhangar#16, tide-xcode#738). A block Windows skips is one under `#ifndef _WIN32`, `#if !defined(_WIN32)` (with no `||`), or the `#elif` or `#else` after `#ifdef _WIN32`. Put the POSIX code inside one and give Windows its own branch under `#else`, as trot-cli's `service/group.c` does. It reads every `.c` and `.h` file but those under `_build`, `.mooncakes`, a `node_modules` at any depth (npm's packages for the tool's tests, from skeleton 45) and a directory whose name starts with `.`. A tool takes the step by `tide-cli upgrade`.
- A tool whose tests leave scratch directories in `/tmp` or `$TMPDIR`, or whose `scratch` package is older than this skeleton's, takes the current one by `tide-cli upgrade`. Where `upgrade` names `scratch/scratch.mbt`, `scratch/scratch_test.mbt`, `scratch/scratch_wbtest.mbt` and `scripts/scratch-left.sh` under `left` (the tool edited them, or wrote its own), run `tide-cli new <tool> --dir <scratch>`, a directory outside the repository, and take those four files from there, with `gate.sh`'s lines that name `scratch` and `TIDE_CLI_SCRATCH`, keeping what the tool added. Never take them from tide-cli's git history: each older skeleton's was replaced for a cause this list gives, skeleton 29's `$TMPDIR` among them. What the skeleton's changed when: 24 made the package and the gate's check, 26 the sweep, 27 its renaming all before removing any, 29 a name that states its maker's pid, 30 the cache directory, 32 the gate's own directory and `TIDE_CLI_SCRATCH`, 49 the sweep of a directory without write permission.
- Whose a scratch directory is (in the cache directory above from skeleton 30, in `$TMPDIR` in skeleton 29 alone, in `/tmp` from an older one), its name says: `<tool>-<name>.<pid>.<random>` was made by a test of `<tool>` (its gate, a landing's, `slimfit`'s mutants, `moon test` by hand), never by the repository whose gate ran beside it.
  - `tide-cli-<name>.…` is tide-cli's own tests': `tide-cli-new.…` those of its binary, each writing a tool there, `tide-cli-scratch-….…` those of the `scratch` package, most others named for their package.
  - `x-<name>.…` (`x-db.…`, `x-serve.…`, `x-stream.…`) and `plans-<name>.…` are made by the gates of the tools `x` and `plans`, which tide-cli's slow gate (`./slow.sh`, at its promotion) writes and runs, unless a tool of that name is on the host.
  - `<tool>-<name>-.…`, a dash before the dot, is from a tool older than skeleton 24, which has no `scratch` package: `tide-cli upgrade` brings it.
  - Where `ps -p <pid>` lists none, the maker has ended and the entry is left over: `scripts/scratch-left.sh sweep` in that tool's checkout removes it, as does its next gate, from skeleton 26; one in `/tmp` or `$TMPDIR` a tool left before its upgrade to skeleton 30 no sweep sees: remove it by hand. One a gate of that tool keeps leaving is a defect of that tool: file it there.
- `truefit.toml`'s `[promises] tests`, as the seed writes it, is `scripts/test-names.sh`, tide-cli's own copied as it is: MoonBit lists no test without running the suite, so it reads each `test "<name>"` from the sources git knows, `#skip` ones aside, builds and runs nothing, and fails when it cannot read them. `slimfit check` has run the tests by then. A `tests` that runs `moon test` to list them runs the suite twice a gate, and piped into `sed` turns a suite that fails into a shorter list.
- A stand-in of a program the tool drives goes in `tests/standins/`; one kept elsewhere is found once `[contract] standins` names its directory, as the seed's comment shows.
- `factorium.toml` names what runs when: `[gate] fast` is `./gate.sh`; `[idle] tasks` is each fit's `next --all` and `tide-cli next --all --json`, the JSON factorium parses, after their `--version` lines. factorium's daemon has no moon on its `PATH`, so `tasks` sources `scripts/moon-path` before them, as `gate.sh` does. It starts by setting a trap that sweeps as the line ends, red or by SIGTERM too: `slimfit next --sample` runs mutants, whose killed tests leave their scratch directories. Both files' current text: `tide-cli new`, into a scratch directory (`tide-cli upgrade --help`).
- The last step of a change, before the gate: `moon info && moon fmt`, then read the `.mbti` diff.

### `tide-cli help hand-in`

Handing a change in: the checks of what it touched, the scripts, README, dependencies and lock file it carries.

#### Green gate

The repo's `gate.sh` defines "may land" ([gate](help:gate)). Where you run it, run it whole. Where the process that runs you runs it on the landing (factorium does), run the checks of what the change touched: the formatter's check, the language's checks with every warning an error, the tests of each package touched, its documentation's examples among them, and `docfit check`.

#### What the change carries

- A script it adds is committed executable (`100755` in `git ls-files -s`).
- The README says how to install the tool and sends the reader to `--help` for the rest. A change to an install line or a requirement changes the README with it.
- A dependency it adds is named in the hand-in with its version, its licence and why no package already in the lock file does the work.
- The lock file is the whole workspace's: commit it with the change that moves it, even where the change is to one package. On a merge conflict only in it, take the base's whole and let the build tool add only what your packages need; never resolve every package again, which moves versions the change has nothing to do with.

#### In MoonBit

- The checks, on the gate's moon (`. scripts/moon-path`): `moon fmt --check`; `moon check --deny-warn --target native`; `moon prove` where a pure package changed; for each package touched, `moon test --target native <its directory>`; `docfit check`.
- moon writes no lock file: `moon.mod` pins each module's version, and is what the change carries.

### `tide-cli help release`

Factorium's `[cut]` runs `packaging/release.sh`, the same script in every tool. When the cut's tag reaches origin, `.github/workflows/release.yml` builds Linux (x86_64, arm64) and Windows (x86_64) archives for the tool's GitHub release. `sunfmin/homebrew-tap` signs and notarizes the macOS arm64 build and checks the Linux archives against that release's `SHA256SUMS` before publishing one formula for both systems.

#### How a user installs a released tool

What a tool's README tells its users, by platform. tide-cli writes no installer: each line below is the home of the script it runs, so a README gives the line and links there, never copying the script.

- On Linux (x86_64, arm64) and macOS arm64, run `brew install sunfmin/tap/<name>`. Linux requires a formula published with the multi-platform template from skeleton 39 or later, or one updated by hand.
- On Linux or Windows x64, download the archive for the platform from the tool's own GitHub release `vX.Y.Z` and check it against `SHA256SUMS`.
- For tide-cli on Windows, run `scoop bucket add sunfmin https://github.com/sunfmin/scoop-bucket` once, then `scoop install sunfmin/tide-cli`. Windows 11 on ARM runs the x64 build through emulation. Other tools need their own Scoop manifest.
- Without GitHub (from China): AtomGit's `sunfminag/homebrew-tap` (https://atomgit.com/sunfminag/homebrew-tap) serves two installers as assets of its `latest` release. Neither names a version: each reads the newest release that `sunfmin/homebrew-tap` mirrored to AtomGit.
  - Windows, in PowerShell, one tool:

    ```powershell
    & ([scriptblock]::Create((irm https://atomgit.com/sunfminag/homebrew-tap/releases/download/latest/install.ps1))) <name>
    ```

    or every tool it knows, `irm https://atomgit.com/sunfminag/homebrew-tap/releases/download/latest/install.ps1 | iex`. It takes `sunfminag/<name>`'s newest release with a Windows archive, checks it against `SHA256SUMS`, puts `<name>.exe` in `%USERPROFILE%\.local\bin` and adds that to the user's `PATH`.
  - macOS: `curl -fsSL https://atomgit.com/sunfminag/homebrew-tap/releases/download/latest/install.sh | sh -s -- <name>`, the signed binary into `~/.local/bin`.

  Each installer knows only the tools it lists by name (`wxread` and `kith-and-kin` when this was written); any other name is refused. A new tool is added to that list in AtomGit's `sunfminag/homebrew-tap`, not in tide-cli or the tool.

#### What a tool needs

- `packaging/release.sh`, which `tide-cli new` writes and `tide-cli upgrade` keeps. It is copied as it is: the tool's name is the last part of `name` in `moon.mod`. A tool with a release script of its own takes this one by deleting its own and running `tide-cli upgrade`.
- `.github/workflows/release.yml`, which `tide-cli new` writes and `tide-cli upgrade` keeps, copied as it is too. On a tag `vX.Y.Z` it runs `release.sh binary vX.Y.Z` on `ubuntu-24.04`, `ubuntu-24.04-arm` and `windows-2025`, and publishes `<name>-X.Y.Z-linux-x86_64.tar.gz`, `…-linux-arm64.tar.gz`, `…-windows-x86_64.zip` and `SHA256SUMS` as the release `vX.Y.Z`, through `release.sh publish`. Its steps write only under `_build/archives`, so a tool may have a package of any name (from skeleton 43). A pull request that changes it or the script builds each and publishes nothing; `workflow_dispatch` with a tag publishes that tag again. `sunfmin/homebrew-tap` mirrors the release to atomgit.com.
- `[cut]` in `factorium.toml`, a seed, so a tool older than its release adds it by hand, as below.
- `description = "…"` in `moon.mod`: the formula's `desc`, as `tide-cli new --description` wrote it. The release checks it (below, "The formula's desc and its agent lines").
- `skills/<name>/SKILL.md`, which `tide-cli new` writes: a tool that has it is an agent's, and its formula says so (below).
- Its repository at `github.com/sunfmin/<name>`: the cut pushes the tag there, and both the tap's workflow and its own build from it.

```toml
[cut]
steps = ["packaging/release.sh prepare $FACTORIUM_VERSION"]
wait = "packaging/release.sh wait $FACTORIUM_VERSION"
formula = "sunfmin/tap/<name>"
limit = 2700
```

`tide-cli doctor` answers the script, the `[cut]` or the gate's `dry` missing, under its rule `release`.

#### The cut's two halves

A cut is two modes of `packaging/release.sh`, run one after the other in one tree at the same commit: `prepare <vX.Y.Z>` is all of it that uses the host, the build at the tag's version; `wait <vX.Y.Z>` builds nothing: it pushes the tag, runs the tap's release workflow on it and waits for that run. `[cut]` runs `prepare` as its step and `wait` as its `wait`, as above. A step holds factorium's heavy queue and is ended by its hold bound, so a cut that waited for GitHub in one (a run queued 15 minutes for a macOS runner, as GitHub at times leaves it) held up everything queued behind it, another cut, and the swap of factorium's daemon to a newer version, among it; `wait` is in no queue, and only its limit ends it (`factorium help factorium-toml`). `cut <vX.Y.Z>` runs both in one process, for a release by hand and for a `factorium.toml` from before the two.

A tool made before skeleton 33 moves there in one change of its own:

1. `tide-cli upgrade`, which rewrites `packaging/release.sh` while it is the skeleton's, giving it both modes.
2. In `factorium.toml`, a seed `upgrade` never writes, `[cut]`'s step `packaging/release.sh cut $FACTORIUM_VERSION` becomes the two lines above, `steps` running `prepare` and `wait` the new key; `tide-cli doctor` names a `[cut]` still running `cut` with no `wait`, under `release`. A step that must follow the release, as tide-xcode's `scripts/qa-trial-next.sh --cut $FACTORIUM_VERSION` filing the trial of the version just published, cannot stay in `steps`, which all run before `wait`: it goes into `wait` after the release, `wait = "packaging/release.sh wait $FACTORIUM_VERSION && scripts/qa-trial-next.sh --cut $FACTORIUM_VERSION"`, and does there no work of the host's (no build, no test suite). A step that must come before the tag stays in `steps`, before or after `prepare`.
3. A factorium from before the key refuses the whole `factorium.toml`: write `wait` once `factorium help factorium-toml` names it on every host that cuts the tool.

A tool whose `release.sh` is its own (dockhand's) does the same in its own words: a mode for the host's part run as the step, one for the wait run as `wait`, and on TERM the tag and the run left together or taken back together, as below.

#### The formula's desc and its agent lines

`build`, and so `dry` and `cut`, checks both before it builds anything, and refuses, exit 1, naming the rule broken.

- The desc, `moon.mod`'s `description`, is one English sentence of what the tool does for an agent. It is refused when it is empty, longer than 80 characters (Homebrew's `MAX_DESC_LENGTH`), starts with the tool's name (in any case), contains `binary` or `parses a command` (how the tool is made, not what it does), or ends with a period. `tide-cli`'s own: `Rules and generator for MoonBit CLIs whose help is the manual agents read first`.
- A tool whose repository holds `skills/<name>/SKILL.md` is an agent's. Its formula's first lines inside the class are `# audience: agent`, then `# agent-when: <text>`, the text being the skill's front-matter `description` on one line (folded lines joined, quotes taken off): the skill is its one home, the formula a copy each release writes. A skill whose description does not begin with `Use when` is refused: an agent chooses the tool by when to reach for it, and the desc's 80 characters cannot hold that. A tool with no skill gets neither line.

A tool made before skeleton 24 adopts these checks in one change of its own:

1. `tide-cli upgrade`, which rewrites `packaging/release.sh` while it is the skeleton's (a release script the tool owns: delete it, then `tide-cli upgrade`).
2. Write `moon.mod`'s `description` to the rules above: in place of the skeleton's old `(the skeleton's stock description)`, or none, say what the tool does.
3. Keep `skills/<name>/SKILL.md`, its description beginning `Use when`, for a tool an agent uses; a tool with none that is an agent's writes one as `tide-cli new` does.
4. Run `packaging/release.sh dry <scratch>`, a directory outside the repository: `<scratch>/<name>.rb` carries the agent lines exactly when the skill is there. Then run the gate.

#### The script's modes

- `release.sh dry [<outdir>]`: what the gate runs ([gate](help:gate)): the cut's build at the development version, its formula checked, nothing published.
- `release.sh build <vX.Y.Z[-pre]> <outdir>` writes the binary `<name>`, checked to be arm64 and to say that version, and the formula `<name>.rb`. The tap fills in the signed macOS archive's URL and all three checksums. The local build needs no signing secret.
- `release.sh binary <vX.Y.Z[-pre]> <outdir>`: `build`'s binary alone, on any host moon runs on: `<name>` (`<name>.exe` on Windows), checked to say that version; no arch check, no formula. What the workflow runs on each runner.
- `release.sh prepare <vX.Y.Z>`: `build` at that version into a temporary directory, and `_build/cut/of` naming the tag and the commit, which `wait` reads. It tags and dispatches nothing.
- `release.sh wait <vX.Y.Z>`: refused, tagging nothing, unless `prepare` ran in this tree at this commit; then the tag pushed to origin, then the release workflow of `sunfmin/homebrew-tap` run on it and waited for: that workflow signs, notarizes and publishes. It builds nothing and resolves no toolchain. A run that lacked a runner (it ended in failure with a job GitHub gave no runner, which so ran no step, and no job that ran and failed) is dispatched again on the same tag, whole, while the limit leaves time: often the macOS job alone lacks one, beside jobs green or skipped. Any other red run fails the cut at once: one with a job that ran and failed, one cancelled, one with no job or only skipped ones. Every red run's annotations are printed, the only reason there is for a job that never ran.
  - The wait is bounded: `RELEASE_WAIT_LIMIT` seconds from `wait`'s start, 2400 unless set, every run dispatched again within it. `[cut]`'s `limit`, which bounds the step and the wait each from its own start, is longer, so the cut gives up by itself before factorium ends it.
  - It exits 75 (`EX_TEMPFAIL`) when the limit is up and all that was wrong is that GitHub gave no runner: the last run lacked one; or it is still going, a job of it waits for a runner and every job that had one is green; or a run before it lacked one, which took the time the run still going needed, and no job of that one has failed (the last two from skeleton 54). The run is cancelled and the tag taken away first, as on any failure. factorium then tries the whole cut again by itself, and reports it only past its setting `cut_room_bound` (`factorium help factorium-toml`), so 75 hides a failure until then. Everything else exits 1: a run with a job that ran and failed, one cancelled, one that has its runners when the limit is up and no run lost before it, one that waits for an approval, one whose jobs could not be read, the tool's own release run red, a tag that could not be taken away. What an earlier run lacked excuses none of these.
  - A tool whose `release.sh` is its own (dockhand's) exits 75 in this case and no other, its own tries over, its run cancelled and its tag taken away: never for an upload, a signature, a notarization or a formula that is wrong, nor for a run that ran and failed or that a person cancelled.
  - The tool's own release run, which the pushed tag starts, makes the archives the tap waits for. When that run ends other than green, the cut fails at once, printing its URL and each failed job's failed steps (from skeleton 43).
  - What it asks GitHub, and what it undoes when it ends or is sent TERM: "How the cut reads the tap's runs", below.
- `release.sh cut <vX.Y.Z>`: `prepare`, then `wait`, in one process, the limit counted from its start.
- `release.sh publish <vX.Y.Z> <dir>`: what the workflow's publish job runs. It writes `SHA256SUMS` of `<dir>`'s archives, uploads them to the release `vX.Y.Z` when it is there or makes it when it is not, then publishes it. A release left a draft (its tag taken away by a cut before this one deleted the release first) is published again: an upload leaves a draft a draft, and no other repository's token sees one, so `sunfmin/homebrew-tap`'s mirror would wait for it until the next cut ran out of time. Neither step makes a tag origin lacks (`--verify-tag`).
- `release.sh moon`: the toolchain `scripts/moon-path` names, installed where this host has none: it prints `moon version`, `moonc -v` and its `MOON_HOME`. `build`, `binary` and `dry` name the pair they built on.

#### How the cut reads the tap's runs

Every call is `gh` on `sunfmin/homebrew-tap`, except the reads of the tool's own run (step 4), in this order:

1. `gh workflow run release.yml -f repo=<name> -f tag=<tag> -f archs=arm64` dispatches a run.
2. `gh run list --workflow release.yml --event workflow_dispatch --json databaseId,displayTitle` finds it: the newest run titled `<name> <tag>` other than the one newest before the dispatch, asked again every 5 seconds while there is none.
3. `gh run view <run> --json status,conclusion` every 15 seconds, until `completed`.
4. With each such read that is not green, when this cut pushed the tag, `gh run list -R sunfmin/<name> --event push --branch <tag> --json databaseId,displayTitle,status,conclusion,url` reads the tool's own run: the newest titled `release <tag>`, other than the one newest before the push, which an earlier cut on the same tag left. Completed with any conclusion but `success`, it ends the cut: `gh run view <run> -R sunfmin/<name> --json jobs` names the failed steps, and the tap's run is cancelled.
5. On a red run of the tap, `gh api repos/sunfmin/homebrew-tap/actions/runs/<run>/jobs` reads each job's `id`, `conclusion`, `runner_id` and how many `steps` it ran. A job not `skipped`, with `runner_id` 0 (or none) and no step, was never given a runner; a run that ended `failure` with such a job, every other one `success`, `skipped` or `cancelled`, lacked a runner. The jobs are taken only from a read that succeeded: a failing `gh api` prints the error's body on stdout, so the read is tried 5 times, 5 seconds apart, and gives no jobs when none succeeds, which is not a run that lacked a runner. The same read, of a run still `queued` or `in_progress` when the limit is up, tells whether a job waits for a runner and whether one failed (`conclusion` is null while a job goes on).
6. `gh api repos/sunfmin/homebrew-tap/check-runs/<job>/annotations` gives each job's annotations, and `gh run view <run> --log-failed` the failed steps' log, both printed on stderr.

A failing `gh run list` or `gh run view` is asked again within the limit. A cut that ends early runs `gh run cancel <run>` on a run not yet completed, also one GitHub made though `gh workflow run` failed, looked for once more. A cut that fails takes away a tag it pushed (`git push origin :refs/tags/<tag>`), after deleting the tool's GitHub release that tag's push made (`gh release delete <tag> -R sunfmin/<name> --yes`, when `gh release view` finds one): left, GitHub would turn it into a draft once its tag is gone, which `sunfmin/homebrew-tap`'s mirror waits on when the next cut pushes the tag again. A green one leaves it, as factorium tags that same commit after the cut, so the tag reaches origin once and runs the tool's release workflow once. A tag origin holds already on `HEAD` is left, and one on another commit fails the cut before any dispatch.

A `wait` (or `cut`) ended by TERM has 2 seconds before factorium kills it, its limit up or its daemon stopping: too short to cancel a run and then take its tag away. While the run it last dispatched goes on, or once it is green, it leaves both the run and the tag, and factorium waits for the version the tag names, installing it once the tap's formula has it. With no such run, none dispatched yet, one asked for that GitHub has not answered (2 seconds hold no look for it) or the last one red, nothing would publish the tag: it takes the tag away first, then the tool's release that tag's push made, and the version is cut again. Never the one left without the other.

#### Trying a cut with nothing published

`cut` reads no file but the repository's and runs every program from `PATH`, which `scripts/moon-path` starts with the toolchain's `bin`. Given a pair already held (`TIDE_CLI_MOON_HOME`, `TIDE_CLI_MOON`, `TIDE_CLI_MOONC`, the home's `moon version` and `moonc -v` printing the two), it asks the channel nothing. So a cut runs with nothing published when, with `HOME` a scratch directory, `$HOME/.moon/bin` is that home and holds stand-ins for the build: `moon` (printing the pair's for `version`, its `build` writing a `main.exe` that says `<name> $RELEASE_VERSION`), `moonc` printing the pair's, `lipo` printing `arm64` and `ruby` that exits 0; outside it, on the `PATH` the cut starts with, as factorium's daemon's, `gh` answering the calls above, and `date` and `sleep` sharing a clock file so the wait takes no real time, since `wait` resolves no toolchain; and the repository (`packaging/release.sh`, `scripts/version.sh`, `scripts/moon-path`, `moon.mod`, one commit) has as `origin` a bare repository beside it. tide-cli's own `scripts/release_wbtest.mbt` is that harness, its `gh` stand-in playing a run green, red, never given a runner (whole, or its macOS job alone), cancelled or without jobs, and the tool's own run green or red, and sending TERM as it answers a given call; copy its stand-ins rather than write new ones.

#### The version

A release's version is its tag's: `build` stamps it, and `moon.mod` is not edited. Any other build says `X.Y.Z+<commits>.g<commit>[.dirty]`, `X.Y.Z` from `moon.mod` ([every-tool](help:every-tool)).

#### The toolchain

A tool builds on MoonBit's default channel's newest toolchain, whatever it is when the build starts: no file pins a version, and none is moved by hand. `scripts/moon-path`, which `tide-cli new` writes and `tide-cli upgrade` keeps, is the one place that names it. Sourced (`. scripts/moon-path`) at the start of the gate, `slow.sh`, `release.sh`, `[idle]` and a CI job, it:

1. reads `https://cli.moonbitlang.com/version.json`, which names the channel's `moon` and `moonc` (`--dev` and nightly builds are other channels, never read);
2. uses `$HOME/.moon` when its `moon version` and `moonc -v` print exactly that pair, else `<root>/<moonc version>`, `<root>` being `${XDG_DATA_HOME:-$HOME/.local/share}/tide-cli/moon` (`TIDE_CLI_MOON_ROOT` sets another);
3. with neither, downloads that version's archive and core by their exact version, checks the archive's sha256 against the channel's, bundles the core and checks the pair, all in a staging directory under `<root>/.stage`; Windows' zip is read by the first `tar` that reads zip (the one on `PATH`, else `$SYSTEMROOT/System32/tar.exe`, as Git Bash's own `tar` is GNU's), else by `unzip`, which GitHub's Windows runner lacks; and only then names it `<root>/<moonc version>` with a link (on Windows, a rename, tried again for 5 s while Windows refuses it). A download cut off, an install killed, or two at once never leave a half toolchain under that name, and never touch another;
4. puts its `bin` first on `PATH`, sets `MOON_HOME`, and exports the pair as `TIDE_CLI_MOON`, `TIDE_CLI_MOONC` and `TIDE_CLI_MOON_HOME`: sourced again under them (`release.sh` under the gate, a CI job's later steps), it keeps that pair and asks nothing, so one run builds on one toolchain however the channel moves meanwhile.

When the channel cannot be read, or the install fails, it says why and the run fails: it never builds on an older toolchain in its place. A toolchain installed stays, beside every other, `$HOME/.moon` among them, which it never changes: a repository still pinning its own reads that one as before. Asking the channel costs a second; a first build on a new version, the download and the core's bundling, about 30. A staging directory an install left when killed is not cleaned up: delete `<root>/.stage` when no build runs. `tide-cli --help` and `--version` read no channel. Outside a repository, `tide-cli moon` runs the copy of `scripts/moon-path` tide-cli carries and answers the pair and its home as one JSON object: a check of the toolchain needs neither a checkout nor a download of the script. A tool takes a fix of `scripts/moon-path` (such as reading Windows' zip without `unzip`, whose lack failed every `windows-x86_64` job of a tool made before it) by running `tide-cli upgrade` and committing what it rewrites.

A tool made by an older tide-cli, whose gate held `moon version` to its `.moon-version`, follows the channel in one change of its own, keeping every file it owns:

1. `tide-cli upgrade`: it rewrites `scripts/moon-path`, `gate.sh` and `packaging/release.sh` and each other file still the skeleton's; a file the tool owns or edited under its header it leaves, naming it under `left`, whose fix shows how to compare it with the skeleton's.
2. Delete `.moon-version`, a seed `upgrade` never writes: nothing reads it now, and `tide-cli doctor` names it. A `gate.sh` the tool owns still reads it: take the skeleton's toolchain lines into it, `. scripts/moon-path` and the line naming the pair, in place of its check (`doctor` names it until then).
3. Run the gate: `moon prove` and `--deny-warn` on the newest compiler are part of the move.

### `tide-cli help words`

Terms go in `GLOSSARY.md` and decisions in `docs/adr/`: see the skill `domain-modeling`.

Each document is registered in `docfit.toml` under its kind, which says how `docfit check` holds it (`docfit check --help`): the generator's `new` has `docfit init` register the README as `readme` and the tool's skill as `skill`; a decision record is `adr` and `GLOSSARY.md` is `glossary`. Markdown compiled into the tool, as its help, is code, not a document: list it under `ignore` in `docfit.toml`.

Module and interface comments: see the skill `comments-first`.

#### In MoonBit

`tide-cli new` writes neither `GLOSSARY.md` nor `docs/adr/`: a tool adds them with its first term and its first decision, and registers each in `docfit.toml` under its kind, or `docfit check` refuses it `unregistered`:

```toml
[documents]
"README.md" = "readme"
"skills/<name>/*.md" = "skill"
"GLOSSARY.md" = "glossary"
"docs/adr/*.md" = "adr"
```

A decision is `docs/adr/<NNNN>-<title>.md`, numbered from `0001`: its title the decision itself, then why, what was seen that forced it, and what else was considered, one decision a file, within the size and the paragraph length `docfit --help` gives for `adr`. A tool's first, whole:

```markdown
# A plan is kept in one file beside the work

An agent's session ends and the next one starts with no memory of its plan. `plans` keeps it in one JSON file at the repository's top, so the next session, or a person, reads it where the work is.

`plans` never writes outside the repository: a plan of one checkout is no other's.

## Considered Options

- **A database in the home directory**: survives the checkout, but a plan then outlives the work it is for.
- **The issue tracker**: needs a network, and an agent offline has no plan.
```

Each sentence of one that a run could break ("never", "only", "at most", "every") is a promise, and the seed `truefit.toml` already reads `docs/adr/*.md` for them (`truefit --help`, "truefit promise"):

1. `truefit promise` lists the candidates, each with its `hash`.
2. `truefit promise --mark <hash> promise`, or `--mark <hash> not --why "<why it promises nothing a run could break>"`, for each; commit `.truefit/marks/`.
3. Each one marked a promise is registered in `truefit.toml`, its `check` naming the moon test that breaks when it does, by the name in its `test "…"`, as the seed's `tests`, `scripts/test-names.sh`, lists them from the sources:

```toml
[[promise]]
name = "plans-writes-only-in-the-repository"
says = "`plans` never writes outside the repository"
source = "docs/adr/0001-a-plan-is-kept-in-one-file-beside-the-work.md:5"
check = ["test plans writes only in the repository"]
```

`truefit promise` exits 0 when every candidate is marked and every promise checked.

### `tide-cli help checklist`

Check each of these before a tool ships.

- [ ] No pure package does I/O; each public function of one carries a contract `moon prove` proves, wherever it can read the body
- [ ] Each pure package proves the tool's own decisions, each contract seen to refuse a broken body ([prove](help:prove))
- [ ] Each command answers in words, a text of several lines as several, and with `--json` in one JSON object; a failure is `error:` and `fix:` lines, with `--json` `{"error"}`, and non-zero either way ([output](help:output))
- [ ] An agent that never saw the tool runs its first command from `--help` and that command's `--help` alone
- [ ] `@help.check` passes in a test, and help names nothing the reader cannot open
- [ ] Every error carries the line that fixes it
- [ ] Killing it mid-run and running it again loses nothing
- [ ] Running a write's `undo` restores the world as it was before the write, and no `undo` line carries a secret value
- [ ] Every command is a `Request` answered by `handle`, its JSON held by a round-trip test; run locally and through `serve`, it answers the same JSON and exit code
- [ ] Each command's help says which machine it reads, and, with `jobs` or `stream`, whether it is a job or a stream
- [ ] `moon check --deny-warn` is clean: every table's `match` is whole
