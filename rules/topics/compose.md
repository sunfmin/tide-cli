## In MoonBit

- The reader's `FromJson` is written by hand and refuses a key it does not know.
- tide-cli's runtime has no `input` yet: a tool reads another command's answer in one function of its effect package, refusing with those same codes, and parses JSON from stdin nowhere else. tide-cli's `doctor` reads neither `compose` nor `remote_shell` yet.
- tide-cli's help package has no heading of fields and no shared flags: a tool declares `--dry-run`, `--db` and `--all` itself, as the skeleton does, each meaning what is said above, and `@help.check` neither counts options nor refuses a flag declared by hand.
