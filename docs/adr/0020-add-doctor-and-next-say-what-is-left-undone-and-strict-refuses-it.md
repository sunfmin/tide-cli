# add, doctor and next say what is left undone, and --strict refuses it

Felix, on 2026-12-12, after a review of tide-cli: "所有的问题都按推荐开票修好" (fix every problem as recommended).

Four answers misled: `add` wrote a capability while leaving a taken-over `cmd/main/main.mbt` that no longer built, and exited 0 saying nothing; `add session` on `postgres` told the tool to `add db`, which `one_store` refuses; `doctor` told the tool to take a capability's file from a bare `tide-cli new`, which writes none; and `next` answered "nothing to do" where `doctor` had left agent-cli unchecked.

The decision recorded with them: "默认兼容并可显式严格" (compatible by default, strict on request), since a taken-over file may be adapted already, and factorium's `[idle]` reads the default answer and exit.

So the CLI says what it leaves undone, and a caller who must not go on past it asks `--strict`:

- `add` and `upgrade` share one plan, which compares the skeleton's file with the capabilities tide-cli.toml records and with the target ones. A file the tool keeps whose skeleton changes, and which does not hold that change, is `left` with `"integrate": true`, in the preview as in the run. Its fix names the commands that write both skeletons outside the repository and the `diff` between them; no fix tells the tool to delete its file. `add --strict` refuses each such file `needs_integration`, writing nothing, tide-cli.toml neither. Without `--strict`, a file left is no fault: exit 0.
- A refusal of `add` names only commands that add the capability: where the tool keeps the other store, `one_store`, naming the capabilities to add in order in a new tool, each with its `--dir`. No new combination of stores is offered.
- A fix that shows the skeleton's file names `tide-cli new`, then `tide-cli add` each recorded capability, in a scratch directory; without a record, or for a template this skeleton no longer has, it says so and names no command.
- `doctor` and `next` answer one scan. Where it is incomplete, `next` says what was not checked and why in its `next`, its keys and exit 0 as ever; `next --strict` adds `unchecked` and `error` and exits 2, apart from a refusal's 1.
- A task's `accept` holds only where its rule was read on its files: `doctor` answers no finding of that rule on them and names that rule in none of its `unchecked`, each begun by its rule's code. Another rule left unchecked does not hold it back.

## Considered Options

- **Refusing by default**: a tool that adapted its taken-over file, and every `[idle]` run reading `next`'s exit 0, would be refused for nothing.
- **Changing only the words of each fix**: an unattended caller reads codes, not words, so it could not stop before a write or tell a scan that found nothing from one that could not look.
- **Accept on no finding alone, or on strict's exit**: a scan that could not read the rule met the first (Felix, 2026-12-12: "那你的推荐开票处理吧"); the second holds a task back for another rule.
