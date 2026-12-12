///|
test "entry keeps an escaped quote and the # after it inside a record's string" {
  assert_eq(
    entry("name = \"pl\\\"#x\" # mine", "name"),
    Some(("name = ", "\"pl\\\"#x\"", " # mine")),
  )
}

///|
test "entry ends a record's string at the quote after an escaped backslash" {
  assert_eq(
    entry("name = \"pl\\\\\" # mine", "name"),
    Some(("name = ", "\"pl\\\\\"", " # mine")),
  )
}

///|
test "entry splits a record's value with a character past the BMP where its remark starts" {
  assert_eq(
    entry("name = \"😀x\"# mine", "name"),
    Some(("name = ", "\"😀x\"", "# mine")),
  )
}

///|
test "unquoted strips only a pair of quotes, never one alone" {
  assert_eq(unquoted("\"plans\""), "plans")
  assert_eq(unquoted("'plans'"), "plans")
  assert_eq(unquoted("\"plansx"), "\"plansx")
  assert_eq(unquoted("plans\""), "plans\"")
  assert_eq(unquoted("'plans\""), "'plans\"")
}

///|
test "rerecorded keeps a skeleton at this version as the record spells it" {
  let text = "skeleton = \"\{VERSION}\" # mine\ncapabilities = []\n"
  assert_eq(
    rerecorded(text, ["db"]),
    "skeleton = \"\{VERSION}\" # mine\ncapabilities = [\"db\"]\n",
  )
}
