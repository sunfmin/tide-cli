A tool is kept aligned with these rules by tide-cli itself: it reads a tool's repository and answers how it has drifted, each drift with its fix.

- `tide-cli doctor` answers the drift (its `--help` lists the rules it reads), `tide-cli next --all` the same as tasks.
- Not read yet, and checked by hand meanwhile: a public function of a pure package that `moon prove` can read and has no contract; a pure package doing I/O; a write with no `undo` or `--dry-run`. A deliberate departure is to be declared in the tool's own file at its root, with the rule it departs from and the decision record that decides it, which must exist; until `doctor` reads that file, a departure is answered by its finding. One only written in a decision record's prose is drift: prose cannot be checked.
