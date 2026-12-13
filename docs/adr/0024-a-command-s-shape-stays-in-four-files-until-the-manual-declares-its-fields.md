# A command's shape stays in four files until the manual declares its fields

tide-cli#89 asked whether a command's shape could be written once, because adding or changing one command of a tool touches `core/core.mbt`, `core/json.mbt`, `cmd/main/main.mbt` and `service/service.mbt`, most of it hand-written JSON.

Measured 2026-12-13 on each tool tide-cli made, at its `origin/proving`. Per commit (`git log --no-merges --name-only`): of the commits that changed core's JSON (`core/*json.mbt`), how many also changed core (`core/core.mbt`, or `core/request.mbt`), then `cmd/main/main.mbt`, then `service/service.mbt`. Then the lines of the `ToJson`/`FromJson` impls for `Request` and `Answer`:

| tool | JSON | +core | +main | +service | JSON lines | Request impls | Answer impls |
|---|---|---|---|---|---|---|---|
| kith-and-kin | 8 | 8 | 5 | 5 | 543 | 196 | 222 |
| mattpocock-cli | 4 | 4 | 3 | 3 | 484 | 116 | 46 |
| moonlight | 5 | 5 | 4 | 4 | 189 | 60 | 43 |
| pstack-cli | 22 | 21 | 21 | 21 | 642 | 429 | 25 |
| tide-xcode | 18 | 17 | 14 | 12 | 590 | 235 | 151 |
| trot-cli | 18 | 11 | 10 | 10 | 744 | 266 | 134 |
| all | 75 | 66 | 57 | 55 | 3192 | 1302 | 621 |

So 55 of 75 commits changed all four files, and 1923 of the 3192 lines are `Request`/`Answer` impls. The diffs' hunk headers show which impls each commit changed: `Request` only in 28 commits, `Answer` only in 7, both in 25, and neither in 15. pstack-cli answers through a generic `Answer::Report(json~ : String)`, so it never changes its `Answer` JSON. Even so, 21 of its 22 commits changed all four files.

So the four files stay. `Request` and `Answer` keep their hand-written JSON (`help handle`), each variant held by its round-trip test. No sketch below lowers the number of files a new command touches without losing a contract:

- **A MoonBit derive.** Tested on moonc 1.0.0-rc2. `repr(...)` tagging is deprecated, and `style` is `flat` or `legacy`. `flat` writes `["Add",{"text":"hi","dry_run":false}]`. `legacy` with `rename_all="snake_case"` writes `{"$tag":"add","text":"hi","dry_run":false}`, and `tag=` is an unknown attribute. It leaves out a `None` field where the shape writes `null`, and refuses `"id": null` on read. It also accepts an unknown key, which `help compose` refuses. An adapter that renames the tag, fills in the nulls and refuses unknown keys would be about as long as the impls it replaces. It would also rest on a style named `legacy`, on a toolchain that no file pins (ADR 0021).
- **A generator reading core's `pkg.generated.mbti`.** It would write `Request`'s JSON both ways from the enum's labelled fields. A new command's diff would still name four files: `core/core.mbt`, the regenerated JSON, `cmd/main/main.mbt` and `service/service.mbt`. Hand edits would drop to three only where the `Answer` is unchanged, which is 28 of the 60 commits that changed these impls. `moon info` writes the `.mbti` only once core compiles, so a broken generated file would block its own input. The `.mbti` also holds no attributes, so a key that differs from its field has nowhere to be declared (tide-xcode writes `capability` as `"module"`).
- **A request built from the parsed arguments at run time.** The help library would turn the matches into `{"command": …, <arg>: …}`, and `from_json` would read that back. This removes each command's arm in `main`, but the JSON impls stay hand-written, so the four files stay four.

## Considered Options

- **Declare each field in the manual, and generate from it.** `@help.CommandHelp` already declares each argument. Adding its JSON key and its type would make it the one home of the command's shape. The `Request` variant, its JSON both ways and the parsing of argv would all be generated from it, at build time or into a committed file counted as touched. A new command with no new `Answer` kind would then be one declaration plus its arm in `handle`. Not done in tide-cli#89: converting each capability section of the skeleton and settling how `upgrade` and `doctor` treat a stale file are design work of their own. Filed as a follow-up. Generating an `Answer` kind is a separate question there, because computed and masked fields need code of their own.
- **Merge `json.mbt` into `core.mbt`.** This lowers the count by one without removing a single line or fact.
