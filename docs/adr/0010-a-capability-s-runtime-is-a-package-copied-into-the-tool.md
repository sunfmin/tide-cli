# A capability's runtime is a package copied into the tool

`tide-cli add db` gives a tool every rule of `tide-cli help database`, held by code the tool does not write: the runtime. It is tide-cli's package `db/`, built and tested in tide-cli, and `add db` copies it into the tool as it is, its tests with it, each file headed as the skeleton's, as `new` copies `help/` and `output/` (ADR 0007): tide-cli is on no registry, and the header keeps the copy tide-cli's, rewritten by `upgrade`, never edited in the tool. The tool's own gate runs the runtime's tests.

The runtime holds what every tool's store does the same: its path, opening it (WAL, a busy timeout, the tool's migrations on `user_version`, each step in its own `BEGIN IMMEDIATE` transaction, a newer store refused unwritten), a read and a write each one transaction with a dry run rolled back, the `changes` table and its cursor, the retention its table `store_config` holds, pruned on write, and the export of every table.

The tool keeps its migrations, a seed `add` writes once, its writes, and in `core` its `Request`, `Answer` and refusals; `core` holds the changes and the export as JSON text, since `moon prove` cannot read a `Json`.

What a capability changes in the files every tool has (`core`, `service`, `cmd/main`) is in their templates, as sections: lines between `{{#db}}` and `{{/db}}` kept only with the capability, after `{{^db}}` only without it. tide-cli.toml's `capabilities` records the choice, and `upgrade` and `doctor` read the skeleton with it. `add` imports the capability's modules into the tool's `moon.mod` at the versions tide-cli's own `moon.mod` pins. The skeleton is 3 from here, so a tide-cli of skeleton 2 refuses a tool with a capability as newer.

## Considered Options

- **The runtime as templates, filled for each tool**: it would be built and tested only in each tool, never in tide-cli.
- **Publishing the runtime to mooncakes.io**: a release of a library, which no decision has made (ADR 0007).
- **A template of `core`, `service` and `cmd/main` for each set of capabilities**: `serve`, `stream` and `jobs` follow `db`, and each set would be a copy; sections compose.
