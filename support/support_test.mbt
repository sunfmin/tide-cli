///|
/// A store with the tables of support, in a directory of its own, which
/// `body` uses and the test then removes.
async fn with_support(body : async (@db.Store) -> Unit) -> Unit {
  @scratch.with_dir("support", async fn(root) {
    let store = @db.open(
      "\{root}/support.db",
      migrations=[],
      tables=@support.tables,
    )
    defer store.close()
    body(store)
  })
}

///|
/// Why `body` was refused, or a failure when it was not.
fn refused(body : () -> Unit raise) -> @support.SupportError raise {
  try body() catch {
    @support.NoTicket(why) => @support.NoTicket(why)
    @support.NoMessage(why) => @support.NoMessage(why)
    @support.TicketClosed(id) => @support.TicketClosed(id)
    @support.TooLong(what~, limit~) => @support.TooLong(what~, limit~)
    @support.TooLarge(what~, limit~) => @support.TooLarge(what~, limit~)
    error => fail("refused for another reason: \{error}")
  } noraise {
    _ => fail("not refused")
  }
}

///|
/// Replies `text` to `ticket` as `operator` in a write of its own.
fn replied(
  store : @db.Store,
  ticket : String,
  text : String,
) -> @support.Replied raise {
  store.write(dry_run=false, tx => {
    @support.reply(tx, ticket~, operator="ana", text~)
  }).0
}

///|
async test "feedback opens a ticket with its attachments; a reply answers it and lands in the user's inbox and queues its push in the same write" {
  with_support(store => {
    let ticket = @support.feedback(
      store,
      user="u1",
      text="it crashes",
      screenshot=b"png",
      diagnostics=b"log",
    )
    assert_eq(ticket.status, "open")
    assert_eq(ticket.attachments, [("screenshot", 3L), ("diagnostics", 3L)])
    assert_eq(@support.tickets(store), [
      { ..ticket, attachments: [("diagnostics", 3L), ("screenshot", 3L)], },
    ])
    assert_eq(@support.attachment(store, ticket.id, Screenshot), b"png")
    assert_eq(@support.inbox(store, "u1"), [])
    let sent = replied(store, ticket.id, "fixed in 1.2")
    let (shown, replies) = @support.ticket(store, ticket.id)
    assert_eq(shown.status, "answered")
    assert_eq(replies.map(r => (r.operator, r.text)), [("ana", "fixed in 1.2")])
    let inbox = @support.inbox(store, "u1")
    assert_eq(inbox.map(m => (m.id, m.kind, m.ticket, m.text, m.read)), [
      (sent.message, "reply", Some(ticket.id), "fixed in 1.2", false),
    ])
    assert_eq(@support.queued(store).map(p => (p.user, p.message)), [
      ("u1", sent.message),
    ])
    // The changes carry no word the user or support wrote.
    let text = ToJson::to_json(store.changes(None).0).stringify()
    assert_true(
      !text.contains("crashes") &&
      !text.contains("fixed") &&
      !text.contains("u1"),
      msg=text,
    )
  })
}

///|
async test "a reply whose write rolls back queues no push and lands in no inbox" {
  with_support(store => {
    let ticket = @support.feedback(store, user="u1", text="hi")
    let rolled = try {
      let _ : (Unit, Bool) = store.write(dry_run=false, tx => {
        @support.reply(tx, ticket=ticket.id, operator="ana", text="hello")
        |> ignore
        fail("the reply's write fails after it")
      })
      false
    } catch {
      _ => true
    }
    assert_true(rolled)
    assert_eq(@support.queued(store), [])
    assert_eq(@support.inbox(store, "u1"), [])
    assert_eq(@support.ticket(store, ticket.id).0.status, "open")
    // So does a dry run.
    store.write(dry_run=true, tx => {
      @support.reply(tx, ticket=ticket.id, operator="ana", text="hello")
    })
    |> ignore
    assert_eq(@support.queued(store), [])
  })
}

///|
async test "a ticket closed takes no reply and the store refuses opening it again or deleting it" {
  with_support(store => {
    let ticket = @support.feedback(store, user="u1", text="hi")
    assert_true(@support.close(store, ticket.id, dry_run=true))
    assert_eq(@support.ticket(store, ticket.id).0.status, "open")
    assert_true(@support.close(store, ticket.id, dry_run=false))
    assert_true(!@support.close(store, ticket.id, dry_run=false))
    assert_eq(
      refused(() => @support.answerable(store, ticket.id) |> ignore),
      TicketClosed(ticket.id),
    )
    assert_eq(
      store.read(tx => @support.replying(tx, ticket.id)),
      "replies to nothing: the ticket `\{ticket.id}` is closed",
    )
    let failed = try {
      replied(store, ticket.id, "late") |> ignore
      ""
    } catch {
      @db.Failed(why) => why
      _ => "another error"
    }
    assert_true(failed.contains("TicketClosed"), msg=failed)
    assert_eq(@support.queued(store), [])
    for
      sql in [
        "UPDATE support_tickets SET status = 'open'", "UPDATE support_tickets SET status = 'answered'",
        "DELETE FROM support_tickets",
      ] {
      let why = try {
        store.write(dry_run=false, tx => tx.execute(sql, [])) |> ignore
        ""
      } catch {
        @db.Failed(why) => why
        _ => "another error"
      }
      assert_true(
        why.contains("never opened again") || why.contains("never withdrawn"),
        msg="\{sql}: \{why}",
      )
    }
    assert_eq(
      refused(() => @support.close(store, "nosuch", dry_run=false) |> ignore),
      NoTicket("no ticket has the id `nosuch`"),
    )
  })
}

///|
async test "the inbox and its unread state are the store's: read on one device, read on every other; a system message sits beside the replies" {
  with_support(store => {
    let ticket = @support.feedback(store, user="u1", text="hi")
    let sent = replied(store, ticket.id, "hello")
    let system = store.write(dry_run=false, tx => {
        @support.notify(tx, user="u1", text="welcome", now=@support.now() + 1L)
      }).0
    let inbox = @support.inbox(store, "u1")
    assert_eq(inbox.map(m => (m.id, m.kind)), [
      (system, "system"),
      (sent.message, "reply"),
    ])
    assert_true(@support.read(store, user="u1", id=sent.message))
    assert_true(!@support.read(store, user="u1", id=sent.message))
    assert_eq(@support.inbox(store, "u1").map(m => m.read), [false, true])
    // Another user's message is none of theirs.
    assert_eq(
      refused(() => @support.read(store, user="u2", id=sent.message) |> ignore),
      NoMessage("no message of the inbox has the id `\{sent.message}`"),
    )
    assert_eq(@support.queued(store).length(), 2)
  })
}

///|
async test "a push is sent once after its write commits; one its sender does not send stays queued" {
  with_support(store => {
    let ticket = @support.feedback(store, user="u1", text="hi")
    let sent = replied(store, ticket.id, "hello")
    let failing : (@support.Push) -> Bool raise = _ => fail("APNs is down")
    assert_eq(@support.deliver(store, failing), 0)
    assert_eq(@support.deliver(store, _ => false), 0)
    assert_eq(@support.queued(store).length(), 1)
    let pushed = []
    assert_eq(
      @support.deliver(store, push => {
        pushed.push((push.user, push.message, push.text))
        true
      }),
      1,
    )
    assert_eq(@support.deliver(store, _ => true), 0)
    assert_eq(pushed, [("u1", sent.message, "hello")])
  })
}

///|
async test "a text or file past its limit is refused before anything is written; a tool's limits lower the runtime's and never raise them" {
  with_support(store => {
    let limits = @support.limits.lowered(
      text=5,
      screenshot=4L,
      diagnostics=@support.limits.diagnostics * 2L,
    )
    assert_eq(limits, {
      text: 5,
      screenshot: 4L,
      diagnostics: @support.limits.diagnostics,
    })
    assert_eq(
      refused(() => {
        @support.feedback(store, user="u1", text="too long", limits~) |> ignore
      }),
      TooLong(what="feedback", limit=5),
    )
    assert_eq(
      refused(() => {
        @support.feedback(
          store,
          user="u1",
          text="hi",
          screenshot=b"12345",
          limits~,
        )
        |> ignore
      }),
      TooLarge(what="screenshot", limit=4L),
    )
    // Given its size alone, a file is refused before it is read.
    assert_eq(
      refused(() => limits.file(Diagnostics, @support.limits.diagnostics + 1L)),
      TooLarge(what="diagnostics", limit=@support.limits.diagnostics),
    )
    assert_eq(@support.tickets(store), [])
    let ticket = @support.feedback(store, user="u1", text="hi")
    // A reply past it raises in its write, which rolls back.
    let failed = try {
      store.write(dry_run=false, tx => {
        @support.reply(
          tx,
          ticket=ticket.id,
          operator="ana",
          text="hello!",
          limits~,
        )
      })
      |> ignore
      ""
    } catch {
      @db.Failed(why) => why
      _ => "another error"
    }
    assert_true(failed.contains("TooLong"), msg=failed)
    assert_eq(@support.queued(store), [])
  })
}

///|
async test "a reply confirmed delivers its push only once committed; planned, or raised in its run, nothing is sent and what was queued stays" {
  @scratch.with_dir("support", async fn(root) {
    let store = @db.open(
      "\{root}/support.db",
      migrations=[],
      tables=@support.tables + @operators.tables,
    )
    defer store.close()
    let ticket = @support.feedback(store, user="u1", text="hi")
    let sent : Array[String] = []
    let up = Ref(false)
    let send : (@support.Push) -> Bool raise = push => {
      if up.val {
        sent.push(push.text)
      }
      up.val
    }
    let reply = (text : String, confirm : String?) => {
      let request : Json = {
        "command": "support",
        "verb": "reply",
        "text": text,
      }
      @support.reply_then_deliver(
        store,
        run => {
          @operators.irreversible(
            store,
            who="ana",
            request~,
            confirm~,
            tx => @support.replying(tx, ticket.id),
            run,
          )
        },
        send,
        ticket=ticket.id,
        operator="ana",
        text~,
        limits=@support.limits.lowered(
          text=5,
          screenshot=@support.limits.screenshot,
          diagnostics=@support.limits.diagnostics,
        ),
      )
    }
    // Its sender down: the push stays queued.
    guard reply("one", None) is Planned(plan) else { fail("not planned") }
    assert_true(reply("one", Some(plan.id)) is Ran(_))
    assert_eq(@support.queued(store).length(), 1)
    // Planned: nothing runs, nothing is sent.
    up.val = true
    assert_true(reply("two", None) is Planned(_))
    assert_eq(sent, [])
    // Its run raises, past its limit: the write rolls back, nothing is sent.
    guard reply("too long", None) is Planned(plan) else { fail("not planned") }
    let raised = try {
      reply("too long", Some(plan.id)) |> ignore
      ""
    } catch {
      @db.Failed(why) => why
      _ => "another error"
    }
    assert_true(raised.contains("TooLong"), msg=raised)
    assert_eq(sent, [])
    assert_eq(@support.queued(store).map(push => push.text), ["one"])
  })
}

///|
async test "a reply committed hands every push queued to the sender, after its write" {
  with_support(store => {
    let ticket = @support.feedback(store, user="u1", text="hi")
    let committed = Ref(false)
    let pushed : Array[(String, Bool)] = []
    let replied = @support.reply_then_deliver(
      store,
      run => {
        let (sent, _) = store.write(dry_run=false, run)
        committed.val = true
        sent
      },
      push => {
        pushed.push((push.text, committed.val))
        true
      },
      ticket=ticket.id,
      operator="ana",
      text="hello",
    )
    assert_eq(pushed, [("hello", true)])
    assert_eq(@support.queued(store), [])
    assert_eq(@support.inbox(store, "u1").map(m => m.id), [replied.message])
  })
}

///|
async test "bearer answers the operator of an op_ credential and the user of an access token, and refuses an ended session and a revoked credential" {
  @scratch.with_dir("support", async fn(root) {
    let store = @db.open(
      "\{root}/support.db",
      migrations=[],
      tables=@support.tables + @session.tables + @operators.tables,
    )
    defer store.close()
    let keys = @session.Keys::parse(
      "first-key-0123456789abcdef0123456789,second-key-0123456789abcdef012345678",
    )
    let (credential, token) = store.write(dry_run=false, tx => {
        @operators.issue(tx, operator="ana", role="admin", contact="a@x")
      }).0
    assert_eq(@support.bearer(store, token, keys), Operator(credential))
    let pair = store.write(dry_run=false, tx => @session.issue(tx, "u1", keys)).0
    assert_eq(@support.bearer(store, pair.access, keys), User("u1"))
    // Ended: the session logged out, the credential revoked.
    assert_true(@session.logout(store, pair.refresh, dry_run=false))
    let ended = try {
      @support.bearer(store, pair.access, keys) |> ignore
      ""
    } catch {
      @session.Bad(why) => why
      error => fail("refused for another reason: \{error}")
    }
    assert_true(ended.contains("ended"), msg=ended)
    store.write(dry_run=false, tx => @operators.revoke(tx, [credential]))
    |> ignore
    let revoked = try {
      @support.bearer(store, token, keys) |> ignore
      ""
    } catch {
      @operators.Bad(why) => why
      error => fail("refused for another reason: \{error}")
    }
    assert_eq(revoked, "it was revoked")
  })
}
