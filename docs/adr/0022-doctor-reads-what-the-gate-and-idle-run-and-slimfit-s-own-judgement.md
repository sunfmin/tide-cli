# doctor reads what the gate and [idle] run, and slimfit's own judgement

Felix, on 2026-12-12, to the recommendation that tide-cli check a tool's slimfit setup and whether its gate and idle work really run their checks: "都按照你的推荐开票做。" (file and fix each as recommended).

Two kinds of breakage passed `doctor` and `next --strict` as clean. A tool with no `slimfit.toml`, or no `.slimfit/baseline.json`, had a gate that refused or held nothing. And `gate.sh` with `echo "slimfit check"`, or an `[idle] tasks` keeping `slimfit --version` and dropping `slimfit next`, still held the words `doctor` looked for.

So the scan reads both, and still runs nothing of the tool's:

- **slimfit judges its own setup.** The scan runs `slimfit doctor` and takes its `no_config`, `bad_config` and `no_baseline` as the `slimfit` rule's findings; a host's noise (`host_busy`, `tool_missing`, `no_target`) is no task. Where slimfit cannot answer, slimfit is `unchecked`, with why.
- **A lost file comes back from git.** A fix takes back the last version git holds (the index, `HEAD`, or before the commit that deleted it); only a baseline never recorded is measured with `slimfit init`, and only a `slimfit.toml` never recorded is written from the skeleton's seed. Nothing is rebuilt or overwritten by tide-cli: `upgrade` writes no seed and no baseline, and answers what is still `missing`.
- **A step counts when a command runs it.** `gate.sh`'s steps and `[idle]`'s `next`s are read as simple commands, comments and quotes taken off: a step runs when its program and subcommand begin a command, other arguments allowed. Printed, or only asked `--version` or, after its subcommand, its help (`--help` or `-h`, before any `--`), is a finding that says so; the step run anywhere else in the script still counts. Handed to a wrapper tide-cli does not read, it is `unchecked`, with how to verify it: run it with a stand-in that records its arguments.
- **The template is the one source** of the `next`s `[idle]` must run: those `tide-cli new` writes.

## Considered Options

- **Every line as the template writes it**: a tool's own arguments and wrappers, which are legitimate, would be drift.
- **Run the gate or the idle line to see**: a diagnosis must not run a tool's scripts, which may be slow or change things.
- **Read the baseline's format here**: slimfit already judges it; a second reading would drift from slimfit's.
- **Read the help word as a run**: until 2026-12-13 a step counted once its program and subcommand began a command, so `slimfit check --help` in `gate.sh`, or `slimfit next --help` in `[idle]`, passed `doctor` and `next --strict` clean while it printed help and exited 0. Felix, 2026-12-12, to the review that found it: "那你的推荐开票处理吧" (file and fix it as recommended): the shared read tells help from a run, and still runs nothing.
