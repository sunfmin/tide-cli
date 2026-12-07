## In MoonBit

- tide-cli's runtime has no `Undo` type: a write's `Answer` writes `undo`, or `"undo": null` with `irreversible`, in its `ToJson`, as the skeleton's `core/json.mbt` does.
