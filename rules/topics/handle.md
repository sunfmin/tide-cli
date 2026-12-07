## In MoonBit

`Help::parse` parses argv into the `Request`; `Request` and `Answer` are enums in a pure package, and `async fn handle(Request) -> Answer` is in the effect package ([packages](help:packages)).

### A command with verbs

`Help::parse` refuses a verb not among the `values`; `value` is the skeleton's, in `cmd/main/main.mbt`, where `core`'s types are `@core.Request` and `@core.NoteVerb`.

```moonbit
{const:EXAMPLE_VERBS}
```

### Their JSON

`derive(ToJson)` writes an enum as `["Add",{"text":"hi","dry_run":false}]`, and its tagging options are deprecated, so `Request` and `Answer` implement `ToJson` and `FromJson` by hand, in the shape above, and a round-trip test holds each variant to it.

- A command with verbs holds an enum of its own in one variant, its verb under `verb` in the same object as `command`.
- An optional field is its value or `null`, never MoonBit's array: `ToJson::to_json` on an `Option` writes `Some(4)` as `[4]` and `None` as `[]`, in a `Request` and an `Answer` alike. `core/json.mbt` writes one with `optional_json` and reads it back with `optional_from`, which reads `null` or no field as `None`.
- The `Answer`'s `FromJson` reads the first variant whose fields fit; a refusal is its variant `Refused`.
