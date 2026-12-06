A tool with `support` answers its users: a user sends feedback from the app, which opens a ticket; the operators read, reply to and close tickets; a reply lands in the user's inbox, and the tool pushes it to their devices.

`tide-cli add support` adds it to a tool with `db`, `serve`, `session` ([sessions](help:sessions)) and `operators` ([operators](help:operators)): the runtime `support/`, every rule below but the push sender, the tool's own.

- Its verbs, each `POST /support/<verb>`: `feedback`, `inbox` and `read`, a user's; `tickets`, `show` and `attachment`, an operator's to read; `reply`, an operator's and irreversible, planned before it is confirmed; `close`, an operator's.
- A ticket is `open` until support replies, `answered` once it has, and `closed` once `close` closed it. Feedback is never withdrawn, and a ticket never opened again.
- The inbox and its unread state are the backend's, so every device of the user reads the same; the tool's own system messages sit beside support's replies.
- The text of feedback and of a reply is bounded, and so are its screenshot and diagnostics file, by size, before either is read, by limits of the tool's core that may lower the runtime's, never raise them.
- A confirmed reply queues its push inside the reply's transaction, so a push is queued if and only if its reply is; the tool sends what it queued after the commit.
- What the user gave is personal ([operators](help:operators)): an operator reads it masked unless revealed. What support wrote is never masked.
