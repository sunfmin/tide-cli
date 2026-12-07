Help is the only manual, written with tide-cli's help package, where each fact's help is written on the type that is its one home.

A tool whose help is not on the help package yet is moved onto it first, in a commit of its own, before the change that touches its help, every command's and refusal code's text moved where its fact lives.

## Where it lives

- Help is Markdown, written on the type that is each fact's one home: the enum of the tool's commands implements `Command`, each variant answering its `CommandHelp` (its name, its group, its text, its arguments); an enum of refusal codes implements `Table`; a topic is a `Topic`. `Help::new` assembles them, `.topic`, `.table` and `.constant` add the rest; nothing is copied by hand.
- A fact left out is a failure, never a silent gap: a command or a refusal code whose variant has no arm in its `match` fails `moon check --deny-warn`, and a command without text fails `check`.
- The same description parses argv (`Help::parse`), so help and parser never disagree.
- A command's verbs are the `values` of its positional `verb` ([handle](help:handle) shows the code).
- An option that takes several values is declared `repeatable=true` (`--flow a --flow b`), never a comma list; `args.values` holds them in order.
- The answer is the Markdown as written, never wrapped. Write each paragraph on one line.

## What it answers

- `--help` answers the index: the tool's own text, then each command's line under its group, then each topic's line. `<command> --help` answers that command whole, `help <topic>` that topic, `help all` the whole manual; `-h` answers what `--help` does. What belongs to no command (how to sign in, the errors' shape, a concept every command shares) is a topic.
- A command's line in the index is the first line of its text; a topic's, the first sentence of its Markdown, so a topic opens with one. The tool's own text sends the reader to `<command> --help` before a command's first run.
- The manual says: what it is, what it needs, what to run first, the commands grouped by who runs them, the rules to know first, and every departure from the output contract.
- A command's help says: when to run it, what it reads and writes, what it answers (every key, with an example object), what it may refuse, what trips you up. Who runs it is its group, declared where it is defined.
- A command's or topic's help is written as a page of its own: its sections are `##` headings, the title left to the manual, which nests them under wherever it places that help.

## What it never does

- A number, an exit code or a code list is written once, in code, and placed in help by a placeholder, its name in braces after `const:` for a constant (`Help::constant`), after `table:` for a table (`Help::table`). A message names a topic by `Help::reference`, never by its name written out.
- Help names nothing its reader cannot open: no decision record numbers, no repository paths, no internal documents. The reader has only the binary.

## Shipping it

- Every tool ships `skills/<tool>/SKILL.md`: a description of when to use it and a few lines that send the agent to `--help`, the index, nothing more.
- `@help.check(manual())` in a test is the one test that keeps the manual whole: every command has text and a group, every argument and refusal code has help, every placeholder and topic link names something, every topic opens with a sentence, none is named `all` and no two share a name. It names every fault at once.
- When a command changes, its help changes in the same commit.
- Test it as a stranger: from `--help` and the command's `--help` alone, could an agent that never saw the tool run it?
