A command answers in words on stdout, made to be read as they are, or, with the global flag `--json`, in exactly one JSON object: that is the output contract.

- The first reader is an agent, and it reads stdout itself: words need no parser, no filter to guess, and no second command. `--json` is for a program. Whether stdout is a terminal decides nothing: an agent's is a pipe, as a program's is.
- A failure in words is an `error:` and a `fix:` line for each fault; with `--json`, `{"error": "…"}`. The exit code is the same either way, and non-zero. Warnings go to stderr.
- An expected outcome is an answer with exit 0, not an error.
- An error names every fault at once, each with the line that fixes it.
- What a program reads is JSON without the flag too, byte for byte the same with it: a stream command's lines, one `{"event": …}` each before its answer, its exit code derived from that last line ([streams](help:streams)); `changes`; `db export`; a refusal of any of them; and what `serve` sends over HTTP ([serve](help:serve)). The top-level help names them.
- Help is Markdown, with `--json` or without. Any other exception to these is named in the top-level help.

## Words

- The words of an answer are made by a pure function in the tool's core, `Answer::words` in `core/words.mbt`, tested without the binary.
- A kind of `Answer` with no words of its own prints its fields, as the help package's `@help.words` writes any JSON: a line `<key>: <value>` each, a list an item per `- `, what a field holds indented under it, nothing as `none`. A new kind needs no arm to be readable. Give one its own where a sentence reads better, such as for an empty list (`no workers`).
- A text of several lines in an answer (a report, a screen) is printed as several lines, never as one with its `\n` escaped.
- Words leave out no field the reader needs next: an id, a cursor, an `undo` line. They are no format: a program that needs a field passes `--json`.

## Refusals

- Every refusal is an entry of one table in a pure package, its table of refusal codes: one enum that implements the help package's `Table`, its `code` the snake_case code, its `help` the variant's help, the variant carrying what its fix needs.
- With `--json` the answer names the fix as a key, not inside prose: `{"error": "<summary>", "faults": [{"code", "message", "fix"}]}`. `doctor` answers `findings`, each `{"finding", "fix"}`.
- A refused command changes nothing.
- Collect every fault before answering; stop early only where past a fault nothing more can be known (a broken byte stream).
- A command whose job is to fail a hook (a `check`) may exit non-zero on its finding: give it its own exit code, distinct from refusals, keep the refusal's shape, and name it in the top-level help. Exit codes are constants, placed in help by a placeholder.
- The exit code, and for a served command the HTTP status, is derived from the refusal in the pure package, never chosen where it is printed ([handle](help:handle)).

## Where it is decided

- `--json` is the help package's shared flag: every tool built on it takes `--json`, before the command or after, and `@help.check` refuses one declared by hand. `Help::json(argv)` says whether a run answers JSON: the flag is given, or its command is a stream (`stream=true` in its help) or one for a program (`json=true`, as `changes` and `db` are).
- `finish` in `cmd/main/main.mbt` is the one place that prints an answer. It asks `Help::json`, and prints the answer's JSON or its words.
- tide-cli's `output` package is the one writer: `@output.words(text)` prints words, `@output.answer(json)` the JSON object, `@output.markdown(text)` help. A reader that closes early ends the tool quietly, nothing on stderr.
- A test of the built binary passes `--json` where it parses, and one reads the words.

## A tool made before skeleton 50

Its commands answered JSON alone. `tide-cli upgrade` gives it `--json` with the help package, whatever `cmd/main/main.mbt` it keeps, and says in its answer, under `callers`, that each program parsing the tool's stdout must now pass the flag. A tool that keeps its own `main.mbt` goes on answering JSON until its `finish` prints words: take `finish` and `printed` from the skeleton's.
