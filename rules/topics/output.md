## In MoonBit

- The table of refusal codes is one enum in a pure package: it implements the help package's `Table`, its `code` the snake_case code the tool prints, its `help` the variant's help, and the variant carries what its fix needs.
- tide-cli's `output` package is the one writer: `@output.answer(json)` prints the answer, `@output.refuse(message)` prints `{"error": …}` and exits 1, `@output.markdown(text)` prints help. A reader that closes early ends the tool quietly, nothing on stderr.
