///|
/// The keys of the tests: the first signs.
let keys_text : String = "first-key-0123456789abcdef0123456789,second-key-0123456789abcdef012345678"

///|
/// A store with the tables of sessions, in a directory of its own, which
/// `body` uses and the test then removes, with the store's path.
async fn with_sessions(body : async (@db.Store, String) -> Unit) -> Unit {
  let root = @fs.tmpdir(prefix="tide-cli-session-")
  defer @fs.remove(root, recursive=true)
  let path = "\{root}/sessions.db"
  let store = @db.open(path, migrations=[], tables=@session.tables)
  defer store.close()
  body(store, path)
}

///|
/// A session of `user`, as the tool's login starts one once it has verified
/// them, at `now`.
fn login(
  store : @db.Store,
  user : String,
  keys~ : String = keys_text,
  now~ : Int64 = @session.now(),
) -> @session.Pair raise {
  let keys = @session.Keys::parse(keys)
  store.write(dry_run=false, tx => @session.issue(tx, user, keys, now~)).0
}

///|
/// Why `body` was refused, or a failure when it was not.
fn refused(body : () -> Unit raise) -> @session.SessionError raise {
  try body() catch {
    @session.NoKeys(why) => @session.NoKeys(why)
    @session.Expired => @session.Expired
    @session.Bad(why) => @session.Bad(why)
    @session.Reused => @session.Reused
    error => fail("refused for another reason: \{error}")
  } noraise {
    _ => fail("not refused")
  }
}

///|
async test "a login's pair: its access token verifies to its user, its refresh token is traded for the next pair" {
  with_sessions((store, _) => {
    let keys = @session.Keys::parse(keys_text)
    let pair = login(store, "u1")
    assert_eq(pair.user, "u1")
    assert_true(pair.access_expires > @session.now())
    assert_true(pair.refresh_expires > pair.access_expires)
    let verified = @session.verify(store, pair.access, keys)
    assert_eq(verified.user, "u1")
    let next = @session.refresh(store, pair.refresh, keys)
    assert_eq(next.user, "u1")
    assert_true(next.refresh != pair.refresh)
    // The same session: one chain, its access token good too.
    assert_eq(
      @session.verify(store, next.access, keys).session,
      verified.session,
    )
  })
}

///|
async test "a refresh token used twice is refused refresh_reused and the pair it was traded for is refused after" {
  with_sessions((store, _) => {
    let keys = @session.Keys::parse(keys_text)
    let pair = login(store, "u1")
    let next = @session.refresh(store, pair.refresh, keys)
    assert_eq(
      refused(() => @session.refresh(store, pair.refresh, keys) |> ignore),
      Reused,
    )
    // Its whole chain ended: the next pair is refused, both its tokens.
    guard refused(() => @session.refresh(store, next.refresh, keys) |> ignore)
      is Bad(_) else {
      fail("the next refresh token was not refused bad")
    }
    guard refused(() => @session.verify(store, next.access, keys) |> ignore)
      is Bad(_) else {
      fail("the next access token was not refused bad")
    }
    // Another session of the user is not touched.
    let other = login(store, "u1")
    assert_eq(@session.verify(store, other.access, keys).user, "u1")
  })
}

///|
async test "logout ends the session's chain; again it changes nothing; its dry run ends nothing" {
  with_sessions((store, _) => {
    let keys = @session.Keys::parse(keys_text)
    let pair = login(store, "u1")
    assert_true(@session.logout(store, pair.refresh, dry_run=true))
    assert_eq(@session.verify(store, pair.access, keys).user, "u1")
    assert_true(@session.logout(store, pair.refresh, dry_run=false))
    assert_true(!@session.logout(store, pair.refresh, dry_run=false))
    guard refused(() => @session.verify(store, pair.access, keys) |> ignore)
      is Bad(_) else {
      fail("its access token was not refused bad")
    }
    guard refused(() => {
        @session.logout(store, "nosuch", dry_run=false) |> ignore
      })
      is Bad(_) else {
      fail("a token never issued was not refused bad")
    }
  })
}

///|
async test "revoke ends every session of the user and its access tokens are refused by another process's store; its dry run ends nothing" {
  with_sessions((store, path) => {
    let keys = @session.Keys::parse(keys_text)
    let first = login(store, "u1")
    let second = login(store, "u1")
    let kept = login(store, "u2")
    assert_eq(@session.revoke(store, "u1", dry_run=true), 2)
    assert_eq(@session.verify(store, first.access, keys).user, "u1")
    // A second server's own connection to the store.
    let other = @db.open(path, migrations=[], tables=@session.tables)
    defer other.close()
    assert_eq(@session.verify(other, second.access, keys).user, "u1")
    assert_eq(@session.revoke(store, "u1", dry_run=false), 2)
    assert_eq(@session.revoke(store, "u1", dry_run=false), 0)
    for access in [first.access, second.access] {
      guard refused(() => @session.verify(other, access, keys) |> ignore)
        is Bad(_) else {
        fail("an access token in its time was not refused after the revoke")
      }
    }
    guard refused(() => @session.refresh(other, first.refresh, keys) |> ignore)
      is Bad(_) else {
      fail("a refresh token was not refused after the revoke")
    }
    assert_eq(@session.verify(other, kept.access, keys).user, "u2")
  })
}

///|
async test "a key is rotated by putting the new one first: old tokens verify and new ones are signed by it" {
  with_sessions((store, _) => {
    let old = "old-key-0123456789abcdef0123456789abc"
    let new = "new-key-0123456789abcdef0123456789abc"
    let before = login(store, "u1", keys=old)
    let rotated = @session.Keys::parse("\{new},\{old}")
    assert_eq(@session.verify(store, before.access, rotated).user, "u1")
    let after = @session.refresh(store, before.refresh, rotated)
    // Signed by the new key: verified by it alone, not by the old.
    assert_eq(
      @session.verify(store, after.access, @session.Keys::parse(new)).user,
      "u1",
    )
    guard refused(() => {
        @session.verify(store, after.access, @session.Keys::parse(old))
        |> ignore
      })
      is Bad(_) else {
      fail("a token signed by the new key verified under the old alone")
    }
  })
}

///|
async test "a token forged or tampered with is bad_credential; one past its time is credential_expired" {
  with_sessions((store, _) => {
    let keys = @session.Keys::parse(keys_text)
    let pair = login(store, "u1")
    let forged = login(store, "u1", keys="unlisted-key-0123456789abcdef0123456")
    guard refused(() => @session.verify(store, forged.access, keys) |> ignore)
      is Bad(_) else {
      fail("a token signed by an unlisted key was not refused bad")
    }
    let parts = pair.access.split(".").map(p => p.to_owned()).collect()
    let other = login(store, "u2").access
      .split(".")
      .map(p => p.to_owned())
      .collect()
    let tampered = "\{parts[0]}.\{other[1]}.\{parts[2]}"
    guard refused(() => @session.verify(store, tampered, keys) |> ignore)
      is Bad(_) else {
      fail("a tampered token was not refused bad")
    }
    guard refused(() => @session.verify(store, "x", keys) |> ignore) is Bad(_) else {
      fail("what is no token was not refused bad")
    }
    // Issued a day ago: both its tokens' times passed, the refresh token's
    // too once its own time is past.
    let old = login(store, "u1", now=@session.now() - 86400000L)
    assert_eq(
      refused(() => @session.verify(store, old.access, keys) |> ignore),
      Expired,
    )
    // The signature is checked before the time: one past its time under no
    // listed key is forged, not expired.
    let old_forged = login(
      store,
      "u1",
      keys="unlisted-key-0123456789abcdef0123456",
      now=@session.now() - 86400000L,
    )
    guard refused(() => {
        @session.verify(store, old_forged.access, keys) |> ignore
      })
      is Bad(_) else {
      fail("a token past its time under an unlisted key was not refused bad")
    }
    assert_eq(
      refused(() => {
        @session.refresh(store, old.refresh, keys, now=old.refresh_expires)
        |> ignore
      }),
      Expired,
    )
  })
}

///|
async test "the store holds no token in plaintext: each refresh token by its hash, no access token" {
  with_sessions((store, _) => {
    let keys = @session.Keys::parse(keys_text)
    let pair = login(store, "u1")
    let next = @session.refresh(store, pair.refresh, keys)
    let dumped = store.dump().stringify()
    for token in [pair.access, pair.refresh, next.access, next.refresh] {
      assert_true(!dumped.contains(token), msg="a token is in the store")
    }
    assert_true(dumped.contains(@session.hashed(pair.refresh)))
    let (changes, _) = store.changes(None)
    let changes = Json::array(changes).stringify()
    assert_true(
      !changes.contains(pair.refresh) && !changes.contains(pair.access),
    )
    assert_true(changes.contains("\"kind\":\"session\""), msg=changes)
  })
}

///|
test "keys: none, or one shorter than 32 bytes, are refused no_session_keys" {
  guard refused(() => @session.Keys::parse(" , ") |> ignore) is NoKeys(why) else {
    fail("no key was not refused")
  }
  assert_eq(why, "no signing key is set")
  guard refused(() => {
      @session.Keys::parse("first-key-0123456789abcdef0123456789,short")
      |> ignore
    })
    is NoKeys(why) else {
    fail("a short key was not refused")
  }
  assert_eq(why, "key 2 is shorter than 32 bytes")
}
