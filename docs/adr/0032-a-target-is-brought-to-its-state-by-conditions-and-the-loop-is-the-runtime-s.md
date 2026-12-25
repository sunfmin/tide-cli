# A target is brought to its state by conditions, and the loop is the runtime's

The owner, on 2026-12-25 (translated): "Open an issue for tide-cli so that it supports this kind. I mean: the commands and tools it makes can have this ability." The kind is the convergent checklist: list every condition for something to work, read each, put right what is missing, safe to run again from any state. Each tool wrote it as a sequence of steps, which breaks in the middle and cannot say what already holds.

So `tide-cli add converge` gives a tool `check`, `apply` and `revert` on a target, and the runtime `converge/`, which holds the loop. The tool declares its conditions once, an enum of its core, and supplies three effects for each: read it, put it right, take it back.

The runtime is pure: it reaches the target only through the functions it is given, so the core imports its types and `moon prove` reads it. One function chooses what is done next, and its contract says so: only a condition read as missing, which the run may put right, once every condition it comes after holds.

What cannot be undone, spends money or is seen outside is declared `Consent` or `Final`, so the loop never does it unasked: consent names the condition, and naming one that takes none is refused. Every state answered is read from the target after the last action, never kept from the action.

`undo` needs a command that takes back one condition, so `revert` is one, and its own `undo` needs an `apply` of one condition, so `--only` is.

How an `apply` ended is its exit code, 38 to 40, not a refusal: its answer is whole, as a wait's that timed out is.

The example's conditions, their effects and their tests are seeds, the tool's own from the start: a tool replaces them and leaves the skeleton's files as they are, for `upgrade`.

## Considered Options

- **The loop in the skeleton's `service`**: copied into each tool, and edited there.
- **Conditions as records with their functions in them**: `moon prove` reads no struct holding an `async` function, and a pure core would hold effects.
- **Rounds counted against a clock for `--wait`**: a clock is one more effect to supply; the loop looks once a pause, `--wait` times.
- **An optional condition left alone unless asked for**: two starts would reach two ends.
