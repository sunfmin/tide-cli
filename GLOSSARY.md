# Glossary

- **Rule**: how a command-line tool is built here, the same whether it is written in Rust (agent-cli) or MoonBit (tide-cli).
- **Topic**: one part of the rules, a page of tide-cli's manual that `tide-cli help <topic>` prints. Its Markdown is a file of `rules/`.
- **Manual**: everything `tide-cli help all` prints: tide-cli's own text, its commands and every topic, in the order to read them.
- **Skill**: `skills/tide-cli/SKILL.md`, the manual under a front matter, generated, never edited by hand.
- **Read whole**: a topic whose Markdown is agent-cli's file as it is, at the pinned commit, because the rule holds for MoonBit as agent-cli words it and the file names no Rust. Kept in `rules/agent-cli/`.
- **MoonBit form**: a topic tide-cli writes itself, in `rules/topics/`: a rule agent-cli's file words for Rust, adapted, or held but not yet split out of its Rust form by agent-cli.
- **Pinned commit**: the agent-cli commit `.agent-cli-rev` names, whose files the topics read whole must equal.
- **Layer**: one step of the order tide-cli is built in; each starts once the one before it has landed.
