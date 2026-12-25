A target (a machine, an account, a repository, a tenant, a device) is brought to a wanted state by listing every condition for it to work, reading each from the target, and putting right only what is missing. Such a command is right from any starting state, and run again changes nothing that is right already. Its opposite is a sequence of steps, which breaks in the middle and cannot say what already holds.

## When it fits

- Setting up, installing, configuring, provisioning, pairing, granting, onboarding, repairing, or answering "why does this not work".
- Each condition can be read back from the target, may be met in part before the tool comes, and may change behind its back.

It does not fit, and a plain write or a [job](help:jobs) does, where:

- a condition cannot be read back: nothing tells done from not done, so the second run does it twice;
- a step cannot be repeated: killed before its answer, it is done again;
- a fixed order is itself the business rule (an approval, then a payment): conditions say what holds, never what happened.

`doctor` is about the tool and its host; `check` is about a target. A tool may build its `doctor` on such a list too, its host the target.

## The conditions

Declared once, in the pure package: for each its name and what holds; those it comes after, which must hold before it can be known; whether the target is well without it; what puts it right; and who does.

- **The tool, by itself**: safe to repeat, and taken back by its own command.
- **The tool, with consent**: what spends money or is seen outside. The declaration says why.
- **The tool, with consent, for good**: what cannot be undone. The declaration says why, and the answer says it in `irreversible`.
- **Only a person**: the declaration says the exact thing to do.

A condition is what holds ("the key is known to the server"), never the step ("upload the key"). One that costs a look at the target is worth it: a condition assumed is the one that broke.

## Reading

- State is read from the target, never remembered from the step that ran: after an action the target is read again, and that reading is the answer.
- A condition is `ok`, `missing` or `unknown`. Unknown is never told as missing: it names what it waits for, a condition before it, or the target itself when it could not be read.
- A connection lost midway keeps what was found; the next run goes on from what it reads.

## Putting right

- `check <target>` observes and changes nothing. `apply <target>` observes, puts right what is missing, and observes again, until all is well or only a person can go on.
- `apply --dry-run` answers the plan: what is missing, what it would do, what needs consent, what a person does.
- Consent is given by name for what the plan lists, `--consent <condition>`, and covers nothing else.
- A condition that cannot be put right keeps its reason, and those that do not come after it are gone on with. Each is tried once a run.
- What only a person can do is answered with the exact thing to do, an exit code of its own, and the same command to run after it. `--wait <seconds>` keeps looking until it is done.
- `undo` holds the lines for what this run changed, the last first, and only that ([state](help:state)).

## In MoonBit

`tide-cli add converge` adds the capability to a tool `tide-cli new` made: the runtime `converge/`, the loop and its answers, with its tests; the commands `check`, `apply` and `revert`; and an example of five conditions, for the tool's own to replace, in files that are the tool's from the start:

- `core/conditions.mbt`: the enum `Condition`, one variant each. `@help.Table` gives its name and what holds; `@converge.Condition` gives `after`, the variants it comes after, each declared before it, and `rule`, who puts it right (`Tool`, `Consent(why)`, `Final(why)` or `Person`), what that does, `{target}` standing for the target, and whether it is optional. `@converge.faults` says what is wrong with a list.
- `service/conditions.mbt`: the effects, three functions of a target and a condition. `observe` answers `Holds` or `Lacks(why)` and raises when it cannot read; `put_right` is safe to repeat; `take_back` undoes that and raises where the target holds something else by now. `raise @converge.Cannot("…")` words the reason. Each is one `match`, so a condition without an arm fails the gate.
- `service/conditions_wbtest.mbt`: from every combination of conditions the same end, a run killed after each action finished by the next, and a `check` and a dry run that write nothing. Keep them for the tool's own conditions: they read the list.

The loop is the runtime's, never written in a tool. What it does next is one function, proved: only a condition read as missing, that the tool may put right, once all it comes after hold.

- An `apply` ends `well` 0, `needs_consent` 38, `needs_person` 39 or `unmet` 40, in its answer's `end` and its exit code; `check` and a dry run exit 0 whatever they find.
- With `serve`, the target is reached from the server. With `operators`, `check` takes a viewer, `apply` and `revert` an admin.
- `check`, `apply` and `revert` are the example's names too: a tool whose words are others (`pair`, `unpair`) renames them in its manual, its `Request` and the lines the runtime writes, `@converge.Line`'s.
