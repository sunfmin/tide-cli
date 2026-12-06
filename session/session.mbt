///|
/// Why a session's command, or a credential, was refused: each is a
/// refusal of the tool's, its code named beside it.
#derive(Eq, Debug)
pub(all) suberror SessionError {
  /// `no_session_keys`: the keys hold none, or one shorter than HS256
  /// takes; says which.
  NoKeys(String)
  /// `credential_expired`: an access or refresh token past its time.
  Expired
  /// `bad_credential`: a token forged, ended (logged out, revoked, its
  /// refresh token reused) or never issued; says which.
  Bad(String)
  /// `refresh_reused`: a refresh token traded before, a stolen copy: its
  /// session's chain is ended.
  Reused
}

///|
/// How long an access token is good for, in milliseconds: 15 minutes.
pub const ACCESS_MS : Int64 = 900000L

///|
/// How long a refresh token is good for, in milliseconds: 30 days.
pub const REFRESH_MS : Int64 = 2592000000L

///|
/// The fewest bytes a key has: HS256's.
const MIN_KEY : Int32 = 32

///|
/// The tables of sessions, kept beside the store's own; `@db.open` makes
/// them, given as its `tables`. A session is a chain of refresh tokens,
/// each traded once for the next; the store keeps each token's SHA-256,
/// never the token.
pub let tables : String =
  #|CREATE TABLE IF NOT EXISTS sessions (
  #|  id TEXT PRIMARY KEY,
  #|  user TEXT NOT NULL,
  #|  started INTEGER NOT NULL,
  #|  refreshed INTEGER NOT NULL,
  #|  ended INTEGER
  #|);
  #|CREATE INDEX IF NOT EXISTS sessions_user ON sessions (user, ended);
  #|CREATE TABLE IF NOT EXISTS session_tokens (
  #|  hash TEXT PRIMARY KEY,
  #|  session TEXT NOT NULL,
  #|  expires INTEGER NOT NULL,
  #|  used INTEGER
  #|);

///|
/// The signing keys: the first signs, every one verifies.
pub struct Keys {
  keys : Array[Bytes]
}

///|
/// The keys `text` lists, `<NAME>_SESSION_KEYS`: separated by commas, the
/// first signing, each at least 32 bytes. A key is rotated by putting the
/// new one first and keeping the old one after it while its tokens live.
pub fn Keys::parse(text : String) -> Keys raise SessionError {
  let keys = text
    .split(",")
    .map(key => key.trim().to_owned())
    .filter(key => key != "")
    .collect()
  if keys.is_empty() {
    raise NoKeys("no signing key is set")
  }
  for i, key in keys {
    if @utf8.encode(key).length() < MIN_KEY {
      raise NoKeys("key \{i + 1} is shorter than \{MIN_KEY} bytes")
    }
  }
  { keys: keys.map(key => @utf8.encode(key)), }
}

///|
/// What a login, or a refresh, answers: the user, the access token and the
/// refresh token, each with when it expires, in milliseconds since the
/// epoch.
#derive(Eq, Debug)
pub(all) struct Pair {
  user : String
  access : String
  access_expires : Int64
  refresh : String
  refresh_expires : Int64
}

///|
/// Who an access token was issued to, once verified: the user and the
/// session it belongs to.
#derive(Eq, Debug)
pub(all) struct Verified {
  user : String
  session : String
}

///|
/// Now, in milliseconds since the epoch.
pub fn now() -> Int64 {
  @env.now().reinterpret_as_int64()
}

///|
/// `n` random bytes from the OS, in hexadecimal: a refresh token, a
/// session's id.
fn random(n : Int32) -> String raise {
  guard @env.rand(n) is Some(bytes) else { fail("the OS gave no random bytes") }
  @crypto.bytes_to_hex_string(bytes)
}

///|
/// The hash the store keeps of `token`: its SHA-256, in hexadecimal.
pub fn hashed(token : String) -> String {
  @crypto.bytes_to_hex_string(@crypto.sha256(@utf8.encode(token)))
}

///|
/// Starts a session of `user`, verified by the tool's login, in the write
/// `tx`, and answers its pair: the login's answer. The session's start is
/// a change of the store.
pub fn issue(
  tx : @db.Tx,
  user : String,
  keys : Keys,
  now~ : Int64 = now(),
) -> Pair raise {
  let session = random(16)
  tx.execute("INSERT INTO sessions VALUES (?, ?, ?, ?, NULL)", [
    Text(session),
    Text(user),
    Int64(now),
    Int64(now),
  ])
  tx.change(
    kind="session",
    id=session,
    from=None,
    to=Some(state(user, now, now, None)),
  )
  paired(tx, user, session, keys, now)
}

///|
/// A session as its changes show it: `{"user", "started", "refreshed",
/// "ended"}`, no token among them.
fn state(
  user : String,
  started : Int64,
  refreshed : Int64,
  ended : Int64?,
) -> Json {
  {
    "user": Json::string(user),
    "started": Json::number(started.to_double()),
    "refreshed": Json::number(refreshed.to_double()),
    "ended": match ended {
      Some(at) => Json::number(at.to_double())
      None => Json::null()
    },
  }
}

///|
/// The next pair of the session `session` of `user`: a refresh token kept
/// as its hash, and an access token signed by the first key.
fn paired(
  tx : @db.Tx,
  user : String,
  session : String,
  keys : Keys,
  now : Int64,
) -> Pair raise {
  let refresh = random(32)
  let refresh_expires = now + REFRESH_MS
  tx.execute("INSERT INTO session_tokens VALUES (?, ?, ?, NULL)", [
    Text(hashed(refresh)),
    Text(session),
    Int64(refresh_expires),
  ])
  let access_expires = now + ACCESS_MS
  let claims : Json = {
    "sub": Json::string(user),
    "sid": Json::string(session),
    "iat": Json::number(now.to_double() / 1000.0),
    "exp": Json::number(access_expires.to_double() / 1000.0),
  }
  let access = @jwt.encode(claims, key=keys.keys[0], algorithm=HS256)
  { user, access, access_expires, refresh, refresh_expires, }
}

///|
/// Ends the session `id`, its whole chain, as of `now`, recording the
/// change: whether it was live.
fn end(tx : @db.Tx, id : String, now : Int64) -> Bool raise {
  let rows = tx.query(
    "SELECT user, started, refreshed FROM sessions WHERE id = ? AND ended IS NULL",
    [Text(id)],
  )
  guard rows is [row] else { return false }
  let (user, started, refreshed) = (row.text(0), row.int64(1), row.int64(2))
  tx.execute("UPDATE sessions SET ended = ? WHERE id = ?", [
    Int64(now),
    Text(id),
  ])
  tx.change(
    kind="session",
    id~,
    from=Some(state(user, started, refreshed, None)),
    to=Some(state(user, started, refreshed, Some(now))),
  )
  true
}

///|
/// The session, its user and when it was refreshed, the refresh token
/// `token` belongs to, with when the token expires and whether it was used
/// and its session ended.
priv struct Held {
  session : String
  user : String
  started : Int64
  refreshed : Int64
  expires : Int64
  used : Bool
  ended : Bool
}

///|
/// What the store holds of the refresh token `token`, found by its hash.
fn held(tx : @db.Tx, token : String) -> Held? raise {
  let rows = tx.query(
    (
      #|SELECT t.session, s.user, s.started, s.refreshed, t.expires,
      #|  t.used IS NOT NULL, s.ended IS NOT NULL
      #|FROM session_tokens t JOIN sessions s ON s.id = t.session
      #|WHERE t.hash = ?
    ),
    [Text(hashed(token))],
  )
  guard rows is [row] else { return None }
  Some({
    session: row.text(0),
    user: row.text(1),
    started: row.int64(2),
    refreshed: row.int64(3),
    expires: row.int64(4),
    used: row.int(5) != 0,
    ended: row.int(6) != 0,
  })
}

///|
/// `session refresh`: trades the refresh token `token` for the next pair,
/// marking it used, in one write. A token used before is a stolen copy:
/// refused `Reused`, and its session's chain ended in the same write, so
/// the pair it was traded for is refused too. A token of an ended session
/// is `Bad`, one past its time `Expired`, one never issued `Bad`.
pub fn refresh(
  store : @db.Store,
  token : String,
  keys : Keys,
  now~ : Int64 = now(),
) -> Pair raise {
  let (traded, _) = store.write(dry_run=false, tx => {
    guard held(tx, token) is Some(held) else {
      return Err(Bad("it is no refresh token this tool issued"))
    }
    if held.ended {
      return Err(Bad("its session has ended"))
    }
    if held.used {
      end(tx, held.session, now) |> ignore
      return Err(Reused)
    }
    if held.expires <= now {
      return Err(Expired)
    }
    tx.execute("UPDATE session_tokens SET used = ? WHERE hash = ?", [
      Int64(now),
      Text(hashed(token)),
    ])
    tx.execute("UPDATE sessions SET refreshed = ? WHERE id = ?", [
      Int64(now),
      Text(held.session),
    ])
    tx.change(
      kind="session",
      id=held.session,
      from=Some(state(held.user, held.started, held.refreshed, None)),
      to=Some(state(held.user, held.started, now, None)),
    )
    Ok(paired(tx, held.user, held.session, keys, now))
  })
  match traded {
    Ok(pair) => pair
    Err(error) => raise error
  }
}

///|
/// `session logout`: ends the session the refresh token `token` belongs
/// to, its whole chain: whether it changed something, an ended session
/// changing nothing. A token never issued is `Bad`. Its `dry_run` ends
/// nothing and answers the same.
pub fn logout(
  store : @db.Store,
  token : String,
  dry_run~ : Bool,
  now~ : Int64 = now(),
) -> Bool raise {
  let (found, changed) = store.write(dry_run~, tx => {
    guard held(tx, token) is Some(held) else { return false }
    end(tx, held.session, now) |> ignore
    true
  })
  if !found {
    raise Bad("it is no refresh token this tool issued")
  }
  changed
}

///|
/// `session revoke`: ends every live session of `user`, so each refresh
/// token and each access token issued to them up to now is refused, on
/// every server sharing the store: how many it ended. Its `dry_run` ends
/// nothing and answers the same.
pub fn revoke(
  store : @db.Store,
  user : String,
  dry_run~ : Bool,
  now~ : Int64 = now(),
) -> Int32 raise {
  let (ended, _) = store.write(dry_run~, tx => {
    let live = tx.query(
      "SELECT id FROM sessions WHERE user = ? AND ended IS NULL ORDER BY id",
      [Text(user)],
    )
    for row in live {
      end(tx, row.text(0), now) |> ignore
    }
    live.length()
  })
  ended
}

///|
/// Verifies the access token `token`: signed by one of `keys`, within its
/// time, and its session not ended, read from the store, so a session
/// ended on one server is refused on every server sharing it. A token
/// signed by no key, or tampered with, is `Bad`; one past its time
/// `Expired`, which only a key that verifies it can say.
pub fn verify(store : @db.Store, token : String, keys : Keys) -> Verified raise {
  let claims = decoded(token, keys)
  guard claims is Object(fields) &&
    fields.get("sub") is Some(String(user)) &&
    fields.get("sid") is Some(String(session)) else {
    raise Bad("it names no user and session")
  }
  let live = store.read(tx => {
    tx.query("SELECT user FROM sessions WHERE id = ? AND ended IS NULL", [
      Text(session),
    ])
  })
  guard live is [row] && row.text(0) == user else {
    raise Bad(
      "its session has ended: logged out, revoked, or its refresh token reused",
    )
  }
  { user, session, }
}

///|
/// The claims of `token`, verified by the first of `keys` that verifies
/// it. `jwt.decode` takes one key: a signature that fails goes on to the
/// next, anything else is the answer, and its signature is checked before
/// its time.
fn decoded(token : String, keys : Keys) -> Json raise SessionError {
  for key in keys.keys {
    let claims : Json = @jwt.decode(token, key~, algorithm=HS256) catch {
      InvalidToken("JWT signature verification failed") => continue
      Expired => raise Expired
      InvalidToken(why) => raise Bad(why)
      _ => raise Bad("it is not a token this tool signed")
    }
    return claims
  }
  raise Bad("no key verifies it")
}
