///|
/// Why a support command was refused: each is a refusal of the tool's, its
/// code named beside it.
#derive(Eq, Debug)
pub(all) suberror SupportError {
  /// `no_ticket`: no ticket has the id, or it holds no such attachment;
  /// says which.
  NoTicket(String)
  /// `no_message`: no message of the user's inbox has the id.
  NoMessage(String)
  /// `ticket_closed`: the ticket, by its id, was closed: it takes no reply,
  /// and is never opened again.
  TicketClosed(String)
  /// `too_long`: a text past its limit: what it is, and the limit, in
  /// characters.
  TooLong(what~ : String, limit~ : Int32)
  /// `too_large`: a file past its limit: what it is, and the limit, in
  /// bytes.
  TooLarge(what~ : String, limit~ : Int64)
}

///|
/// What a ticket may hold beside its text, each at most one.
#derive(Eq, Debug)
pub(all) enum Attachment {
  Screenshot
  Diagnostics
}

///|
/// The attachment's name, as the store, a request and an answer write it.
pub fn Attachment::name(self : Attachment) -> String {
  match self {
    Screenshot => "screenshot"
    Diagnostics => "diagnostics"
  }
}

///|
/// The attachment named `name`, if one is.
pub fn Attachment::parse(name : String) -> Attachment? {
  [Screenshot, Diagnostics].iter().find_first(a => a.name() == name)
}

///|
/// The bounds of what a user or an operator sends: the characters of a
/// text, the bytes of a screenshot and of a diagnostics file.
#derive(Eq, Debug)
pub(all) struct Limits {
  text : Int32
  screenshot : Int64
  diagnostics : Int64
}

///|
/// The runtime's limits, which a tool's core may lower, never raise.
pub let limits : Limits = {
  text: 10000,
  screenshot: 8388608L,
  diagnostics: 2097152L,
}

///|
/// `self` lowered to the tool's own limits: each the least of the two, so
/// a tool's limit above the runtime's leaves the runtime's.
pub fn Limits::lowered(
  self : Limits,
  text~ : Int32,
  screenshot~ : Int64,
  diagnostics~ : Int64,
) -> Limits {
  {
    text: least(self.text, text),
    screenshot: least(self.screenshot, screenshot),
    diagnostics: least(self.diagnostics, diagnostics),
  }
}

///|
fn[T : Compare] least(a : T, b : T) -> T {
  if b < a {
    b
  } else {
    a
  }
}

///|
/// Refuses `text`, the text of `what`, past the limit: `TooLong`.
pub fn Limits::text(
  self : Limits,
  what : String,
  text : String,
) -> Unit raise SupportError {
  if text.iter().count() > self.text {
    raise TooLong(what~, limit=self.text)
  }
}

///|
/// Refuses a file of `size` bytes as the attachment `attachment`, past its
/// limit: `TooLarge`. Given the size alone, it refuses before the file is
/// read.
pub fn Limits::file(
  self : Limits,
  attachment : Attachment,
  size : Int64,
) -> Unit raise SupportError {
  let limit = match attachment {
    Screenshot => self.screenshot
    Diagnostics => self.diagnostics
  }
  if size > limit {
    raise TooLarge(what=attachment.name(), limit~)
  }
}

///|
/// The tables of support, kept beside the store's own; `@db.open` makes
/// them, given as its `tables`. The store refuses deleting a ticket and
/// moving one back: feedback is never withdrawn, and a ticket closed, or
/// answered, is never opened again.
pub let tables : String =
  #|CREATE TABLE IF NOT EXISTS support_tickets (
  #|  id TEXT PRIMARY KEY,
  #|  user TEXT NOT NULL,
  #|  status TEXT NOT NULL CHECK (status IN ('open', 'answered', 'closed')),
  #|  text TEXT NOT NULL,
  #|  opened INTEGER NOT NULL,
  #|  answered INTEGER,
  #|  closed INTEGER
  #|);
  #|CREATE INDEX IF NOT EXISTS support_tickets_opened
  #|  ON support_tickets (opened, id);
  #|CREATE TRIGGER IF NOT EXISTS support_tickets_kept
  #|BEFORE DELETE ON support_tickets
  #|BEGIN SELECT RAISE(ABORT, 'feedback is never withdrawn'); END;
  #|CREATE TRIGGER IF NOT EXISTS support_tickets_forward
  #|BEFORE UPDATE OF status ON support_tickets
  #|WHEN OLD.status = 'closed' OR (NEW.status = 'open' AND OLD.status <> 'open')
  #|BEGIN SELECT RAISE(ABORT, 'a ticket is never opened again'); END;
  #|CREATE TABLE IF NOT EXISTS support_attachments (
  #|  ticket TEXT NOT NULL,
  #|  name TEXT NOT NULL,
  #|  data BLOB NOT NULL,
  #|  PRIMARY KEY (ticket, name)
  #|);
  #|CREATE TABLE IF NOT EXISTS support_replies (
  #|  id TEXT PRIMARY KEY,
  #|  ticket TEXT NOT NULL,
  #|  operator TEXT NOT NULL,
  #|  text TEXT NOT NULL,
  #|  at INTEGER NOT NULL
  #|);
  #|CREATE INDEX IF NOT EXISTS support_replies_ticket
  #|  ON support_replies (ticket, at);
  #|CREATE TABLE IF NOT EXISTS inbox (
  #|  id TEXT PRIMARY KEY,
  #|  user TEXT NOT NULL,
  #|  kind TEXT NOT NULL,
  #|  ticket TEXT,
  #|  text TEXT NOT NULL,
  #|  at INTEGER NOT NULL,
  #|  read INTEGER
  #|);
  #|CREATE INDEX IF NOT EXISTS inbox_user ON inbox (user, at);
  #|CREATE TABLE IF NOT EXISTS pushes (
  #|  id INTEGER PRIMARY KEY AUTOINCREMENT,
  #|  user TEXT NOT NULL,
  #|  message TEXT NOT NULL,
  #|  queued INTEGER NOT NULL,
  #|  sent INTEGER
  #|);

///|
/// Who sent the bearer `token` to the tool's server, verified against the
/// store, so a credential ended on any server sharing it is refused: an
/// operator's credential, told by its prefix, or else a user's access
/// token, signed by one of `keys`, answered by its user's id. A refusal is
/// `operators`' or `session`'s.
pub fn bearer(
  store : @db.Store,
  token : String,
  keys : @session.Keys,
) -> @operators.Bearer[String] raise {
  @operators.bearer(store, token, user=token => {
    @session.verify(store, token, keys).user
  })
}

///|
/// Now, in milliseconds since the epoch.
pub fn now() -> Int64 {
  @env.now().reinterpret_as_int64()
}

///|
/// 8 random bytes from the OS, in hexadecimal: an id.
fn random_id() -> String raise {
  guard @env.rand(8) is Some(bytes) else { fail("the OS gave no random bytes") }
  @crypto.bytes_to_hex_string(bytes)
}

///|
/// A ticket, as the store holds it.
#derive(Eq, Debug)
pub(all) struct Ticket {
  id : String
  user : String
  /// `open`, `answered` or `closed`.
  status : String
  /// Personal: the tool masks it unless revealed.
  text : String
  opened : Int64
  /// Each attachment it holds, by its name, with its size in bytes.
  attachments : Array[(String, Int64)]
}

///|
/// A ticket as its changes show it: its status and times, nothing the user
/// wrote, since every reader of the changes reads it.
fn state(
  status : String,
  opened : Int64,
  answered : Int64?,
  closed : Int64?,
) -> Json {
  let at = (time : Int64?) => {
    match time {
      Some(time) => Json::number(time.to_double())
      None => Json::null()
    }
  }
  {
    "status": Json::string(status),
    "opened": at(Some(opened)),
    "answered": at(answered),
    "closed": at(closed),
  }
}

///|
/// Opens a ticket of `user`'s feedback: `text`, and a `screenshot` and
/// `diagnostics` when given, each within `limits` or refused `TooLong` or
/// `TooLarge` before anything is written. Its opening is a change of the
/// store.
pub fn feedback(
  store : @db.Store,
  user~ : String,
  text~ : String,
  screenshot? : Bytes,
  diagnostics? : Bytes,
  limits~ : Limits = limits,
  now~ : Int64 = now(),
) -> Ticket raise {
  limits.text("feedback", text)
  let attached = [(Screenshot, screenshot), (Diagnostics, diagnostics)].filter_map(a => {
      a.1.map(data => (a.0, data))
    },
  )
  for a in attached {
    limits.file(a.0, a.1.length().to_int64())
  }
  let id = random_id()
  store.write(dry_run=false, tx => {
    tx.execute(
      "INSERT INTO support_tickets VALUES (?, ?, 'open', ?, ?, NULL, NULL)",
      [Text(id), Text(user), Text(text), Int64(now)],
    )
    for a in attached {
      tx.execute("INSERT INTO support_attachments VALUES (?, ?, ?)", [
        Text(id),
        Text(a.0.name()),
        Blob(a.1),
      ])
    }
    tx.change(
      kind="ticket",
      id~,
      from=None,
      to=Some(state("open", now, None, None)),
    )
  })
  |> ignore
  {
    id,
    user,
    status: "open",
    text,
    opened: now,
    attachments: attached.map(a => (a.0.name(), a.1.length().to_int64())),
  }
}

///|
/// Every ticket, oldest first.
pub fn tickets(store : @db.Store) -> Array[Ticket] raise {
  store.read(tx => found(tx, None))
}

///|
/// The tickets `id` names, every one when `None`, oldest first, read in
/// `tx`.
fn found(tx : @db.Tx, id : String?) -> Array[Ticket] raise {
  let id : @moondb.Value = match id {
    Some(id) => Text(id)
    None => Null
  }
  let sizes : Map[String, Array[(String, Int64)]] = Map([])
  for
    row in tx.query(
      "SELECT ticket, name, length(data) FROM support_attachments WHERE ?1 IS NULL OR ticket = ?1 ORDER BY ticket, name",
      [id],
    ) {
    let held = sizes.get(row.text(0)).unwrap_or([])
    held.push((row.text(1), row.int64(2)))
    sizes[row.text(0)] = held
  }
  tx
  .query(
    "SELECT id, user, status, text, opened FROM support_tickets WHERE ?1 IS NULL OR id = ?1 ORDER BY opened, id",
    [id],
  )
  .map(row => {
    id: row.text(0),
    user: row.text(1),
    status: row.text(2),
    text: row.text(3),
    opened: row.int64(4),
    attachments: sizes.get(row.text(0)).unwrap_or([]),
  })
}

///|
/// A reply to a ticket, as the store holds it: never personal.
#derive(Eq, Debug)
pub(all) struct Reply {
  id : String
  operator : String
  text : String
  at : Int64
}

///|
/// The ticket `id` and its replies, oldest first; `NoTicket` when none has
/// the id.
pub fn ticket(store : @db.Store, id : String) -> (Ticket, Array[Reply]) raise {
  let shown = store.read(tx => {
    let replies = tx
      .query(
        "SELECT id, operator, text, at FROM support_replies WHERE ticket = ? ORDER BY at, rowid",
        [Text(id)],
      )
      .map(row => {
        id: row.text(0),
        operator: row.text(1),
        text: row.text(2),
        at: row.int64(3),
      })
    found(tx, Some(id)).get(0).map(ticket => (ticket, replies))
  })
  guard shown is Some(shown) else {
    raise NoTicket("no ticket has the id `\{id}`")
  }
  shown
}

///|
/// The attachment `attachment` of the ticket `id`, whole; `NoTicket` when
/// no ticket has the id, or it holds none.
pub fn attachment(
  store : @db.Store,
  id : String,
  attachment : Attachment,
) -> Bytes raise {
  let rows = store.read(tx => {
    tx.query(
      "SELECT data FROM support_attachments WHERE ticket = ? AND name = ?",
      [Text(id), Text(attachment.name())],
    )
  })
  guard rows is [row] else {
    raise NoTicket("no ticket `\{id}` holds a \{attachment.name()}")
  }
  row.blob(0)
}

///|
/// The ticket `id`, which a reply may go to: `NoTicket` when none has the
/// id, `TicketClosed` once closed.
pub fn answerable(store : @db.Store, id : String) -> Unit raise {
  match store.read(tx => held(tx, id)) {
    None => raise NoTicket("no ticket has the id `\{id}`")
    Some(held) if held.status == "closed" => raise TicketClosed(id)
    Some(_) => ()
  }
}

///|
/// What the store holds of a ticket a reply or a close changes.
priv struct Held {
  user : String
  status : String
  opened : Int64
  answered : Int64?
}

///|
/// The ticket `id` as a reply or a close reads it in `tx`, if one has the
/// id.
fn held(tx : @db.Tx, id : String) -> Held? raise {
  match
    tx.query(
      "SELECT user, status, opened, answered FROM support_tickets WHERE id = ?",
      [Text(id)],
    ) {
    [row] =>
      Some({
        user: row.text(0),
        status: row.text(1),
        opened: row.int64(2),
        answered: if row.is_null(3) {
          None
        } else {
          Some(row.int64(3))
        },
      })
    _ => None
  }
}

///|
/// What a reply to the ticket `id` would do, in words, read in `tx`: its
/// plan, which must still hold when it is confirmed, so a ticket answered
/// or closed in between changes it.
pub fn replying(tx : @db.Tx, id : String) -> String raise {
  match held(tx, id) {
    Some(ticket) if ticket.status == "closed" =>
      "replies to nothing: the ticket `\{id}` is closed"
    Some(ticket) =>
      "replies to the ticket `\{id}`, \{ticket.status}, landing in its user's inbox, and queues its push"
    None => "replies to nothing: no ticket has the id `\{id}`"
  }
}

///|
/// A reply sent: its id, and the message it landed as in the user's inbox.
#derive(Eq, Debug)
pub(all) struct Replied {
  reply : String
  message : String
}

///|
/// Replies `text` as `operator` to the ticket `ticket`, in the write `tx`:
/// the reply, the ticket `answered`, the message in its user's inbox and
/// its push, queued in the same write, so a push is queued if and only if
/// its reply is. A ticket closed or missing raises, and the write rolls
/// back with nothing queued.
pub fn reply(
  tx : @db.Tx,
  ticket~ : String,
  operator~ : String,
  text~ : String,
  limits~ : Limits = limits,
  now~ : Int64 = now(),
) -> Replied raise {
  limits.text("reply", text)
  guard held(tx, ticket) is Some(held) else {
    raise NoTicket("no ticket has the id `\{ticket}`")
  }
  if held.status == "closed" {
    raise TicketClosed(ticket)
  }
  let id = random_id()
  tx.execute("INSERT INTO support_replies VALUES (?, ?, ?, ?, ?)", [
    Text(id),
    Text(ticket),
    Text(operator),
    Text(text),
    Int64(now),
  ])
  if held.status == "open" {
    tx.execute(
      "UPDATE support_tickets SET status = 'answered', answered = ? WHERE id = ?",
      [Int64(now), Text(ticket)],
    )
    tx.change(
      kind="ticket",
      id=ticket,
      from=Some(state("open", held.opened, None, None)),
      to=Some(state("answered", held.opened, Some(now), None)),
    )
  }
  let message = message(tx, held.user, "reply", Some(ticket), text, now)
  { reply: id, message, }
}

///|
/// Replies `text` as `operator` to the ticket `ticket`, `reply`, in the
/// write `commit` runs it in, then hands each push queued to `send`, the
/// tool's sender, as `deliver` does: only once that write committed with
/// the reply, never when it raised or left the reply unrun, and a sender
/// that fails leaves the push queued, its error never the reply's.
/// `commit` is the irreversible command's protocol, which may answer its
/// plan without running the reply; answers what `commit` answered.
pub fn[A] reply_then_deliver(
  store : @db.Store,
  commit : ((@db.Tx) -> Replied raise) -> A raise,
  send : (Push) -> Bool raise,
  ticket~ : String,
  operator~ : String,
  text~ : String,
  limits~ : Limits = limits,
  now~ : Int64 = now(),
) -> A raise {
  let replied = Ref(false)
  let answer = commit(tx => {
    let sent = reply(tx, ticket~, operator~, text~, limits~, now~)
    replied.val = true
    sent
  })
  if replied.val {
    // Committed: what it queued is sent now, never before.
    let _ = deliver(store, send, now~) catch { _ => 0 }
  }
  answer
}

///|
/// Puts a system message of the tool's own, `text`, in `user`'s inbox
/// beside support's replies, its push queued, in the write `tx`: its id.
pub fn notify(
  tx : @db.Tx,
  user~ : String,
  text~ : String,
  now~ : Int64 = now(),
) -> String raise {
  message(tx, user, "system", None, text, now)
}

///|
/// A message of `kind` in `user`'s inbox, unread, and its push queued, in
/// the write `tx`: its id. Its arrival is a change, without its text or
/// its user.
fn message(
  tx : @db.Tx,
  user : String,
  kind : String,
  ticket : String?,
  text : String,
  now : Int64,
) -> String raise {
  let id = random_id()
  let ticket_value : @moondb.Value = match ticket {
    Some(ticket) => Text(ticket)
    None => Null
  }
  tx.execute("INSERT INTO inbox VALUES (?, ?, ?, ?, ?, ?, NULL)", [
    Text(id),
    Text(user),
    Text(kind),
    ticket_value,
    Text(text),
    Int64(now),
  ])
  tx.execute(
    "INSERT INTO pushes (user, message, queued, sent) VALUES (?, ?, ?, NULL)",
    [Text(user), Text(id), Int64(now)],
  )
  tx.change(kind="message", id~, from=None, to=Some(read_state(kind, false)))
  id
}

///|
/// A message as its changes show it.
fn read_state(kind : String, read : Bool) -> Json {
  { "kind": Json::string(kind), "read": Json::boolean(read) }
}

///|
/// A message of a user's inbox: a reply of support's, or a system message
/// of the tool's own.
#derive(Eq, Debug)
pub(all) struct Message {
  id : String
  /// `reply` or `system`.
  kind : String
  /// The ticket a reply answers; `None` for a system message.
  ticket : String?
  text : String
  at : Int64
  read : Bool
}

///|
/// Every message of `user`'s inbox, newest first, read from the store, so
/// every device of the user reads the same.
pub fn inbox(store : @db.Store, user : String) -> Array[Message] raise {
  store
  .read(tx => {
    tx.query(
      "SELECT id, kind, ticket, text, at, read IS NOT NULL FROM inbox WHERE user = ? ORDER BY at DESC, rowid DESC",
      [Text(user)],
    )
  })
  .map(row => {
    id: row.text(0),
    kind: row.text(1),
    ticket: if row.is_null(2) {
      None
    } else {
      Some(row.text(2))
    },
    text: row.text(3),
    at: row.int64(4),
    read: row.int(5) != 0,
  })
}

///|
/// Marks the message `id` of `user`'s inbox read, for every device of
/// theirs: whether it changed something, since one read before stays so.
/// `NoMessage` when their inbox holds none of the id.
pub fn read(
  store : @db.Store,
  user~ : String,
  id~ : String,
  now~ : Int64 = now(),
) -> Bool raise {
  // A refusal is answered out of the write, so nothing it read is written.
  let (marked, _) = store.write(dry_run=false, tx => {
    let rows = tx.query(
      "SELECT kind, read IS NOT NULL FROM inbox WHERE id = ? AND user = ?",
      [Text(id), Text(user)],
    )
    guard rows is [row] else { return None }
    if row.int(1) != 0 {
      return Some(false)
    }
    tx.execute("UPDATE inbox SET read = ? WHERE id = ?", [Int64(now), Text(id)])
    tx.change(
      kind="message",
      id~,
      from=Some(read_state(row.text(0), false)),
      to=Some(read_state(row.text(0), true)),
    )
    Some(true)
  })
  guard marked is Some(changed) else {
    raise NoMessage("no message of the inbox has the id `\{id}`")
  }
  changed
}

///|
/// Closes the ticket `id`: whether it changed something, since one closed
/// before stays so. With `dry_run` it answers the same and writes nothing.
/// `NoTicket` when none has the id.
pub fn close(
  store : @db.Store,
  id : String,
  dry_run~ : Bool,
  now~ : Int64 = now(),
) -> Bool raise {
  let (closed, _) = store.write(dry_run~, tx => {
    guard held(tx, id) is Some(held) else { return None }
    if held.status == "closed" {
      return Some(false)
    }
    tx.execute(
      "UPDATE support_tickets SET status = 'closed', closed = ? WHERE id = ?",
      [Int64(now), Text(id)],
    )
    tx.change(
      kind="ticket",
      id~,
      from=Some(state(held.status, held.opened, held.answered, None)),
      to=Some(state("closed", held.opened, held.answered, Some(now))),
    )
    Some(true)
  })
  guard closed is Some(changed) else {
    raise NoTicket("no ticket has the id `\{id}`")
  }
  changed
}

///|
/// A push queued for a message of a user's inbox, not yet sent.
#derive(Eq, Debug)
pub(all) struct Push {
  id : Int64
  user : String
  message : String
  text : String
  queued : Int64
}

///|
/// Every push queued and not sent, oldest first.
pub fn queued(store : @db.Store) -> Array[Push] raise {
  store
  .read(tx => {
    tx.query(
      "SELECT p.id, p.user, p.message, i.text, p.queued FROM pushes p JOIN inbox i ON i.id = p.message WHERE p.sent IS NULL ORDER BY p.id",
      [],
    )
  })
  .map(row => {
    id: row.int64(0),
    user: row.text(1),
    message: row.text(2),
    text: row.text(3),
    queued: row.int64(4),
  })
}

///|
/// Sends each push queued, after the write that queued it committed: `send`
/// is the tool's sender, answering whether it sent it. One sent is marked
/// so in a write of its own and never sent again; one not sent, or whose
/// sender raised, stays queued for the next. Answers how many it sent.
pub fn deliver(
  store : @db.Store,
  send : (Push) -> Bool raise,
  now~ : Int64 = now(),
) -> Int32 raise {
  let mut sent = 0
  for push in queued(store) {
    let ok = send(push) catch { _ => false }
    if ok {
      store.write(dry_run=false, tx => {
        tx.execute("UPDATE pushes SET sent = ? WHERE id = ? AND sent IS NULL", [
          Int64(now),
          Int64(push.id),
        ])
      })
      |> ignore
      sent += 1
    }
  }
  sent
}
