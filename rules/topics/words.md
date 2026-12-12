## In MoonBit

`tide-cli new` writes neither `GLOSSARY.md` nor `docs/adr/`: a tool adds them with its first term and its first decision, and registers each in `docfit.toml` under its kind, or `docfit check` refuses it `unregistered`:

```toml
[documents]
"README.md" = "readme"
"skills/<name>/*.md" = "skill"
"GLOSSARY.md" = "glossary"
"docs/adr/*.md" = "adr"
```

A decision is `docs/adr/<NNNN>-<title>.md`, numbered from `0001`. Each sentence of one that a run could break ("never", "only", "at most", "every") is a promise, and the seed `truefit.toml` already reads `docs/adr/*.md` for them (`truefit --help`, "truefit promise"):

1. `truefit promise` lists the candidates, each with its `hash`.
2. `truefit promise --mark <hash> promise`, or `--mark <hash> not --why "<why it promises nothing a run could break>"`, for each; commit `.truefit/marks/`.
3. Each one marked a promise is registered in `truefit.toml`, its `check` naming the moon test that breaks when it does, by the name in its `test "…"`, as the seed's `tests`, `scripts/test-names.sh`, lists them from the sources:

```toml
[[promise]]
name = "the-binary-names-itself-tide-cli"
says = "the binary names itself `tide-cli`"
source = "docs/adr/0001-tide-cli-is-agent-cli-s-moonbit-version-built-in-layers.md:5"
check = ["test the binary names itself tide-cli"]
```

That one is tide-cli's own: its `GLOSSARY.md`, `docs/adr/` and `truefit.toml` are an example of each. `truefit promise` exits 0 when every candidate is marked and every promise checked.
