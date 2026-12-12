///|
test "adapted ignores blank lines: one the skeleton adds or takes away is no change the tool's file must hold" {
  // The skeleton adds `b` after a blank line; the tool's file holds `b`
  // with no blank line.
  assert_true(adapted("a\nb", was="a", will="a\n\nb"))
  // The skeleton takes a blank line away; the tool's file keeps one.
  assert_true(adapted("a\n\nb", was="a\n\nc", will="a\nb"))
}
