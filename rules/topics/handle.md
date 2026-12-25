## In MoonBit

`Help::parse` parses argv; `Request` and `Answer` are enums in a pure package, and `async fn handle(Request) -> Answer` is in the effect package ([packages](help:packages)). The `Answer`'s JSON is what `--json` prints and `serve` sends; without the flag the command prints its words, `Answer::words` ([output](help:output)).

### A command's fields, declared once

The manual is the one home of a command's shape. Each argument that is a field of its command's `Request` declares it on `@help.Arg`:

- `field=`, its type: `Text` a `String`, `Whole` an `Int32`, `Switch` a flag's `Bool`, `Code("Role")` a `@help.Table` type whose JSON is its code, `Optional(…)` its value or `null`, `List(…)` a repeatable option's values. An option with a `default` reads it when the argument, or the key, is left out.
- `key=`, its JSON key, when it is not the argument's name in snake case.
- `verbs=`, the verbs that take it; with none, it is a field beside every verb.

A command that is no request, such as `help` or `serve`, says `request=false`; a verb the binary answers itself, such as `job run`, is in its positional `verb`'s `own`.

From that, `Help::request_source` writes `core/request.mbt`: the `Request`, one variant per command, a command's verbs an enum of its own, `<Command>Verb`, and their `ToJson` and `FromJson` in the shape above, refusing a key they do not know. `Help::request` reads a command's argv into that JSON, refusing a field its verb needs and was not given, so `main` turns every command into its `Request` in one arm. `cmd/main`'s test holds the file to the manual, and run with `<NAME>_REQUEST=write` writes it again; `core/moon.pkg` leaves it out of `moon fmt`.

A new command is then its help in `cmd/main/main.mbt`, each field declared, `core/request.mbt` written again, and its arm in `handle`: three files, one of them generated. A new kind of `Answer` adds `core/core.mbt` and `core/json.mbt`, whose JSON is still written by hand; its words come from that JSON until `core/words.mbt` gives it an arm.

The example below is a command with two verbs and a flag beside them: its help, then the `Request` generated from it.

```moonbit
{const:EXAMPLE_VERBS}
```

```moonbit
{const:EXAMPLE_REQUEST}
```

### Their JSON

`derive(ToJson)` writes an enum as `["Add",{"text":"hi","dry_run":false}]`, and its tagging options are deprecated, so the `Request`'s JSON is generated as above and the `Answer`'s written by hand, in the shape above, and a round-trip test holds each variant to it.

- An optional field is its value or `null`, never MoonBit's array: `ToJson::to_json` on an `Option` writes `Some(4)` as `[4]` and `None` as `[]`. The generated `Request` and an `Answer`, in `core/json.mbt`, write one with `@help.nullable`; an `Answer` reads it back with `optional_from`, which reads `null` or no field as `None`.
- A refusal is the `Answer`'s variant `Refused`.

### A tool whose `Request` is written by hand

A tool made before skeleton 23 writes its `Request` and its JSON by hand, and `tide-cli upgrade` leaves them: it rewrites `core/request.mbt` only beside a `cmd/main/main.mbt` still the skeleton's. To adopt the generator, declare each field in the manual, add the skeleton's test of `core/request.mbt` to `cmd/main` and `core/moon.pkg`'s `formatter`, run `<NAME>_REQUEST=write moon test --target native -p <name>/cmd/main` once while the hand-written `Request` still builds, then delete it, its verbs' enums and their JSON, and turn `main`'s arms into the one that calls `Help::request`. A key that differs from its field's name keeps its JSON with `key=`.
