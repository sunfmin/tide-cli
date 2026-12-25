A tool with `serve` answers its `handle` over HTTP too, so a client on another machine runs the same commands with the same answers.

`tide-cli add serve` adds the capability to a tool `tide-cli new` made: the runtime `serve/`, which holds every rule below but auth and the load balancer's proxies, and its tests, so the tool writes only how its own requests and answers map onto it: each refusal's status, beside its exit code, and each request's file fields.

## Builds

- One binary of the tool's one name holds it all: `handle` in the process, `<name> serve`, and the client, chosen by `--server <url>` or the environment variable `<NAME>_SERVER`. With neither, it calls `handle` in the process.

## HTTP

- HTTP/1.1 and JSON, served and called with `moonbitlang/async`'s `http`. Each command has one path, derived from the manual's commands: `POST /<command>`, or `POST /<command>/<verb>` for each verb its positional `verb` lists. The client takes the path from the `Request`'s JSON, its `command` and `verb`. The request body is the `Request`, the response body the `Answer`, both JSON whatever the client prints: `--json` is never sent, as the client says the answer in words or JSON itself. The status is derived from the refusal as the exit code is ([handle](help:handle)).
- The body is the tool's whole `Request` as its `ToJson` writes it, not the subcommand's arguments alone. A `--dry-run` left out is false.
- The path routes and authenticates; the body alone says which command `handle` runs. An unknown path is refused `unknown_path` (404), a body that is not a `Request` `bad_request` (400). A caller of an open path is anyone, whatever its body names, so `handle` decides from the caller's identity, never from the path it was sent to.
- `<name> help api`, made from the same help, lists every path with its command's line, derived each time it is asked for: never a second home of the API.

## Files

- A command that takes a file, such as a photo, has a file parameter. Locally it is a path, `--photo <path>`; over HTTP the body is `multipart/form-data`, the part `request` the `Request` as JSON, in which the file is the name of its part, and a part of that name holding the file.
- The tool declares how large a file may be once, a constant of its core; a larger file is refused `too_large` (413), locally before it is read, served as soon as the server has read past the limit and the room the request beside it takes.
- On the server each file is written to a directory of its own, the field naming its part rewritten to its path there, and removed once `handle` has answered.
- A stream or a job takes no file.

## Listening

- `serve` listens on `127.0.0.1` by default, without auth, and refuses any other address without an authenticator (`not_loopback`); an address it cannot listen on, such as a port in use, is refused `listen_failed`. Port 0 takes a free one.
- Once it listens it prints `{"serving": "<url>"}` on stdout, written at once, not buffered: a caller waits for that line to know the URL.
- A client that cannot reach `--server`, or is answered what is not an answer, is refused `no_server` (502).
- A tool serves another machine only with an authenticator, and only once its own decision record decides its auth: how a caller logs in, and how its credential is issued and kept.

## Auth

- The tool's core defines its caller's identity, an enum of its own (`Anyone`, `Operator`, `User(id)`), and `handle` takes it beside the `Request`. Whether a caller may do a command is `handle`'s to answer, from it.
- The authenticator reads the request's headers and answers the identity or a refusal, `no_credential`, `bad_credential` or `credential_expired` (401), or `forbidden` (403). The paths any caller may call (a health check, the login itself) are listed as open, never authenticated.
- A command run in the process, with no HTTP, has no request to authenticate: the tool passes `handle` the identity its help names for a local run.

## Behind a load balancer

- HTTPS ends at the load balancer: `serve` speaks plain HTTP. Its data is in the Postgres store ([database](help:database)), each process stateless.
- The client's address is read from `X-Forwarded-For` only for a request from a proxy the tool names as trusted; otherwise it is the peer.
- `GET /healthz` answers 200 `{"live": true}` while the process serves; `GET /readyz` answers 200 `{"ready": true}` while it is not draining, else `not_ready` (503). Neither is authenticated.
- Sent SIGTERM, the server takes no new connection, answers `/readyz` `not_ready`, and ends once every request it is answering is answered, within a bound under what its container is given to stop: past it, it cuts what is left. A connection a client keeps open, idle, never holds it.
- Each request has an id, its `X-Request-Id` or one made up, which the answer carries back; every request is one JSON line on stderr, `{"request_id", "client", "method", "path", "status", "ms"}`.
