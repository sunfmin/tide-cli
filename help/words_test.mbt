///|
test "an answer in words: a line per field, a list's items under it, nothing said as none" {
  let answer : Json = {
    "plan": "inbox",
    "open": true,
    "left": 2,
    "undo": Json::null(),
    "note": "",
    "tags": ["a", "b"],
    "gone": [],
    "store": { "path": "/s", "tables": {} },
    "steps": [
      { "step": "read", "why": ["x"] },
      { "step": "write", "why": Json::null() },
    ],
  }
  inspect(
    @help.words(answer),
    content=(
      #|plan: inbox
      #|open: true
      #|left: 2
      #|undo: none
      #|note: ""
      #|tags:
      #|  - a
      #|  - b
      #|gone: none
      #|store:
      #|  path: /s
      #|  tables: none
      #|steps:
      #|  - step: read
      #|    why:
      #|      - x
      #|  - step: write
      #|    why: none
    ),
  )
  assert_eq(@help.words({}), "none")
  assert_eq(@help.words([]), "none")
}

///|
test "a text of several lines is as many lines, in a field, a list and alone" {
  let text = "first \"quoted\"\n\n  indented\n"
  inspect(
    @help.words({ "report": text, "all": [text] }),
    content=(
      #|report:
      #|  first "quoted"
      #|
      #|    indented
      #|all:
      #|  - first "quoted"
      #|
      #|      indented
    ),
  )
  assert_eq(@help.words(Json::string(text)), "first \"quoted\"\n\n  indented")
}

///|
test "a refusal in words is an error and a fix line for each fault" {
  inspect(
    @help.words({
      "error": "the command was refused: see each fault",
      "faults": [
        { "code": "no_worker", "message": "no worker `a`", "fix": "list them" },
        { "code": "bad_name", "message": "two\nlines", "fix": "name it" },
      ],
    }),
    content=(
      #|error: no worker `a`
      #|fix: list them
      #|error:
      #|  two
      #|  lines
      #|fix: name it
    ),
  )
  // One that names no fault, and an answer that says more than an error.
  assert_eq(@help.words({ "error": "no topic `x`" }), "error: no topic `x`")
  assert_eq(
    @help.words({ "error": "incomplete", "faults": [] }),
    "error: incomplete",
  )
  assert_eq(
    @help.words({ "task": Json::null(), "error": "incomplete" }),
    "task: none\nerror: incomplete",
  )
  assert_eq(
    @help.words({ "error": "odd", "faults": ["x"] }),
    "error: odd\nfaults:\n  - x",
  )
}
