# A command answers in words, and in JSON with --json

Until skeleton 49 every command answered one JSON object on stdout, agent-cli's rule. The owner, on 2026-12-25, watching an agent use a tool tide-cli had just made: "我看这些命令返回的都是 JSON，然后你还会用 JQ 重新查一下。是不是不太方便使用？不如直接返回给你能理解的？" The agent piped nearly each answer through `jq`: a longer command each time, a filter to guess, and a wrong filter's empty output read as an empty answer. A text of several lines arrived as one string, its `\n` escaped.

So a command, of a tool and of tide-cli, answers in words, and with the global flag `--json` in the one JSON object it answered before. A refusal in words is an `error:` and a `fix:` line for each fault. The exit code is the same in both. A stream's lines, `changes`, `db export` and what `serve` sends over HTTP are read by programs, and stay JSON with or without the flag.

The help library owns the flag: `Help::new` gives it to every tool, and `Help::json` says whether a run answers JSON. So an upgraded tool takes `--json` even while its own `main.mbt` still answers JSON alone, and its callers can pass the flag before it changes. The words are the core's pure `Answer::words`; a kind with none of its own has its fields', by `@help.words`.

`output` and `compose` become tide-cli's own topics whole (ADR 0003), as agent-cli's text says there is no `--json`.

`upgrade` tells a tool from before skeleton 50, under `callers`, that each program parsing its stdout must now pass `--json`. `doctor` finds an `[idle] tasks` that runs `tide-cli next` without it, as factorium parses that answer.

## Considered Options

- **JSON by default, a flag for words**: the first reader, an agent, would pass the flag on every command.
- **Choose by whether stdout is a terminal**: an agent's stdout is a pipe, as a program's is, so the terminal tells nothing.
- **Change agent-cli's common topics and move the pin**: the owner named tide-cli only; the Rust tools stay as they are.
