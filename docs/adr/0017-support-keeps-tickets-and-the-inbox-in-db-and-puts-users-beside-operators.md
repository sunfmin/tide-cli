# Support keeps tickets and the inbox in db, and puts users beside operators

`tide-cli add support` gives a tool the rules of `tide-cli help support`. Its runtime `support/` keeps a ticket as a row of `support_tickets`, its attachments, its replies, the inbox and the pushes in tables beside it. The store's triggers refuse deleting a ticket and moving one back to `open`, or out of `closed`: feedback is never withdrawn and a ticket never opened again, whatever writes the store.

A reply is an irreversible command of `operators`, planned then confirmed. Its plan names the ticket's status, so a ticket answered or closed between plan and confirm refuses it `plan_changed`, its write rolled back. The confirmed write inserts the reply, the inbox's message and its push together, so a push is queued if and only if its reply is; after the commit the tool's sender is handed each queued push and marks it sent. The sender is the tool's own, as the login is: a stub that sends nothing, so pushes stay queued until the tool writes one on its push library.

The core holds the limits, `MAX_SUPPORT_TEXT`, `MAX_SCREENSHOT` and `MAX_DIAGNOSTICS`, and the service takes the least of each and the runtime's. A file is refused by its size, before it is read, by the client and again by `handle`. A feedback carries one screenshot and one diagnostics file, since a field of `serve`'s request names one file.

`support` requires `db`, `serve`, `session` and `operators`, refused `needs_capability`, so `session` and `operators` now go together, ADR 0016's `not_with` lifted.

The bearer is told by its prefix: `op_` an operator's credential, else a user's access token. A user stands below every role: the core's `Request::users`, one exhaustive `match`, declares the commands a user runs, and `Caller::refusal` refuses them every other `forbidden`, and refuses an operator a user's own. A local run's caller is `here`. What the user wrote is `Personal`; a ticket's and a message's changes carry neither text nor user. The skeleton is 10.

## Considered Options

- **The push sent inside the reply's write**: a reply rolled back would have pushed anyway, and a slow push would hold the write lock.
- **A user's place as a role below `viewer`**: a role admits every command below it, and `support tickets` is a `viewer`'s that no user may read.
- **Several screenshots in one feedback**: `serve` sends one file per field; a field of several files is its own change.
