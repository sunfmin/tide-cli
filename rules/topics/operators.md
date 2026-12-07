## In MoonBit

`tide-cli add operators` adds it to a tool with `db` and `serve`: the runtime `operators/`. Beside `session`, users run only their own commands.

- Each command's needs are one exhaustive `match` over the tool's `Request`, which `moon check --deny-warn` fails without an arm for every command.
- A personal field is typed `Personal` in the tool's code.
