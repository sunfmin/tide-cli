Check each of these before a tool ships.

- [ ] No pure package does I/O; each public function of one carries a contract `moon prove` proves, wherever it can read the body
- [ ] Each pure package proves the tool's own decisions, each contract seen to refuse a broken body ([prove](help:prove))
- [ ] Each command answers in words, a text of several lines as several, and with `--json` in one JSON object; a failure is `error:` and `fix:` lines, with `--json` `{"error"}`, and non-zero either way ([output](help:output))
- [ ] An agent that never saw the tool runs its first command from `--help` and that command's `--help` alone
- [ ] `@help.check` passes in a test, and help names nothing the reader cannot open
- [ ] Every error carries the line that fixes it
- [ ] Killing it mid-run and running it again loses nothing
- [ ] Running a write's `undo` restores the world as it was before the write, and no `undo` line carries a secret value
- [ ] Every command is a `Request` answered by `handle`, its JSON held by a round-trip test; run locally and through `serve`, it answers the same JSON and exit code
- [ ] Each command's help says which machine it reads, and, with `jobs` or `stream`, whether it is a job or a stream
- [ ] `moon check --deny-warn` is clean: every table's `match` is whole
