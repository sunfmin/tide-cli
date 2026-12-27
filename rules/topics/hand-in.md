## In MoonBit

One director coordinates work with `ringmaster` in one directory on one branch. From a Rex pane, use `ringmaster start` for a second agent or `ringmaster plan` for a group of tasks. For the findings of `tide-cli doctor`, see `tide-cli next --help`. A service without a Rex pane can print a plan for the director.

- Test just the changes you make, using `. scripts/moon-path` and `moon test --target native <package>`. Commit your changes. Use `ringmaster ask` for a decision you need from the director and `ringmaster done` to report the commit and tests.
- The director keeps `ringmaster wait` running, answers with `ringmaster tell`, reviews the combined changes, runs the whole [gate](help:gate) once and pushes the default branch when green. `ringmaster log` shows the crew's reports and decisions. `ringmaster changes --since <cursor>` lists changes since a previous read.
- File work left for later as a GitHub issue. Only when the owner asks for a [release](help:release), run `sendoff plan NAME`, review the plan, then run `sendoff run <plan id>`.
- moon writes no lock file: `moon.mod` pins each module's version, and is what the change carries.
