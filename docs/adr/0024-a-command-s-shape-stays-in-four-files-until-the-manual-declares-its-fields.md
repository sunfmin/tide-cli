# A command's shape stays in four files until the manual declares its fields

Superseded by ADR 0025, which makes the manual the declaration.

A tool's new command touches `core/core.mbt`, `core/json.mbt`, `cmd/main/main.mbt` and `service/service.mbt`. Measured 2026-12-13 on the six tools tide-cli made, each at `origin/proving`, with `git log --no-merges --name-only`. 55 of the 75 commits that changed core's JSON also changed the other three files. In those JSON files, the hand-written `Request` impls are 1302 of 3192 lines and the `Answer` impls are 621.

By the diffs' hunk headers, 28 commits changed only `Request`'s impls, 7 only `Answer`'s, and 25 both. pstack-cli never changes its `Answer` JSON, yet 21 of its 22 commits still touched all four files.

So the four files stay, and `Request` and `Answer` keep the JSON written by hand that `help handle` specifies. No sketch cuts the files without losing a contract:

- **A derive.** On moonc 1.0.0-rc2, `repr(...)` is deprecated, and `style` is either `flat` (`["Add",{…}]`) or `legacy` (`{"$tag":"add",…}`, and `tag=` is an unknown attribute). Both leave out a `None` field where the shape writes `null`; `legacy` refuses `"id": null` and accepts an unknown key. An adapter that fixed all three would be about as long as the impls, and would rest on a style named `legacy` on a toolchain no file pins (ADR 0021).
- **A generator that reads core's `.mbti`.** The diff would still name four files, the regenerated JSON among them. Hand edits would drop to three only where `Answer` is unchanged. The `.mbti` exists only once core compiles, and it has no place to declare a key that differs from its field (tide-xcode's `capability` is `"module"`).
- **Building the `Request` JSON from parsed argv at run time.** It removes `main`'s arm for each command, but the impls stay, so the count stays four.

## Considered Options

- **The manual as the one declaration.** Give each argument of `@help.CommandHelp` its JSON key and type, then generate the `Request` variant, its JSON and the argv parsing from it. A command that adds no `Answer` kind would then be its declaration plus its arm in `handle`. Filed as a follow-up, since the skeleton's capability sections and the handling of stale generated files are design work of their own.
- **Merging `json.mbt` into `core.mbt`.** This lowers the count without removing a line.
