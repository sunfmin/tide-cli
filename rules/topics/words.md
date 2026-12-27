## In MoonBit

`tide-cli new` writes neither `GLOSSARY.md` nor `docs/adr/`: a tool adds them with its first term and its first decision, and registers each in `docfit.toml` under its kind, or `docfit check` refuses it `unregistered`:

```toml
[documents]
"README.md" = "readme"
"CLAUDE.md" = "agent"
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
