A tool with `operators` is run by its operators, the people of its back office and the AI they drive, through its client: each holds a credential of their own with a role, each command declares the role it needs, every write is a row of an audit only ever appended to, and an irreversible command answers its plan before it runs.

It is deferred: built once its signing library has been tried. It needs a store and `serve` ([serve](help:serve)).

- `operator issue --operator <name> --role <role>` issues one person a credential, shown once; the store keeps only its hash. `operator revoke` ends every credential of a person, `operator list` lists them, never a token.
- The roles are ordered, least first, each admitting every command the roles before it admit. Each command declares the least role that may call it, in one exhaustive `match` over the tool's `Request`, and a caller below it is refused `role_needed` (403) before `handle` runs.
- Every call of a write, answered or refused, is one row of an audit table that refuses every update and delete. A request carries no secret, since its row keeps it whole.
- Without `--confirm`, an irreversible command answers its plan, `{"plan", "plan_id", "plan_expires", "confirm", "changed": false}`, and changes nothing; with `--confirm <plan-id>` beside the same arguments it runs only if the same operator, command, request and plan still hold, once. Otherwise it is refused, `no_plan`, `plan_used`, `plan_expired` or `plan_changed`, and nothing runs.
- Every field of an answer that holds personal information is marked in the tool's code and masked unless revealed: `--reveal` sends the fields whole to a role that may see them, and the call is a row of the audit.
