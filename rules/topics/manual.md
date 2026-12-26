## In MoonBit

- The help library is tide-cli's help package, copied into the tool by `tide-cli new` and kept by `upgrade`. It imports nothing but `moonbitlang/core`, so a module tide-cli did not make takes it by copying `help/` from a new tool's scratch directory.
- The enum of the tool's commands implements `Command`, each variant answering its `CommandHelp` (its name, its group, its text, its arguments); an enum of refusal codes implements `Table`; a topic is a `Topic`. `Help::new` assembles them, `.topic`, `.table` and `.constant` add the rest.
- A command or a refusal code whose variant has no arm in its `match` fails `moon check --deny-warn`, and a command without text fails `@help.check`.
- The same description parses argv (`Help::parse`), so help and parser never disagree.
- An argument every command takes is given to `Help::new`, never repeated in a `CommandHelp`. `help all` lists it once, on the tool's own page, and says before the commands that each takes it; `<command> --help`, read alone, lists it after the command's own.
- A command's verbs are the `values` of its positional `verb` ([handle](help:handle) shows the code).
- An option that takes several values is declared `repeatable=true` (`--flow a --flow b`), never a comma list; `args.values` holds them in order.
- A placeholder is the name of a constant in braces after `const:` (`Help::constant`), of a table after `table:` (`Help::table`); a message names a topic by `Help::reference`.
- `@help.check(manual())` in a test is the help library's `check`: every command has text and a group, every argument and refusal code has help, every placeholder and topic link names something, every topic opens with a sentence, none is named `all` and no two share a name. It names every fault at once; it does not count options or read shared flags ([compose](help:compose)).

### Its interface

````moonbit
{const:HELP_INTERFACE}
````
