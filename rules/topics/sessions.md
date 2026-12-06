A tool with `session` keeps its users' sessions: its login issues a short access token and a refresh token, any of its servers verifies the access token, and the refresh token is traded once for the next pair.

`tide-cli add session` adds it to a tool with `db` and `serve` (else `needs_capability`): the runtime `session/`, every rule below but the login, left a stub refusing `no_login`.

- How a user proves who they are is the tool's own login command, decided in its own decision record on auth. Once it has verified the user, it issues a session and answers `{"user", "access", "access_expires", "refresh", "refresh_expires"}`, times in milliseconds since the epoch.
- The access token is signed and short-lived; the refresh token is random bytes, and the store keeps only its hash, never the token.
- `session refresh --refresh <token>` trades the token for a new pair, marking it used. The token used again is a stolen copy: it is refused `refresh_reused`, and its whole chain is ended, so its user logs in again.
- `session logout --refresh <token>` ends the session's chain; `session revoke --user <id>` ends every session of the user and refuses every access token issued to them up to now, on every server sharing the store. Both take `--dry-run` and are irreversible ([state](help:state)).
- A missing token is refused `no_credential`, an expired one `credential_expired`, and a forged or revoked one `bad_credential`, each 401.
- The signing keys come from the environment, `<NAME>_SESSION_KEYS`, out of the tool's secrets: the first key signs and every key verifies, so a key is rotated by putting the new one first.
