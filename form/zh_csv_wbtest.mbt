///|
test "opt-in Unicode CSV retains quoted text and rejects BOM" {
  let f = Form::open(text_fixture(), font=b"bad")
  assert_eq(
    f.records_from_csv("customer\n\"李明, A\"")[0].get("customer"),
    Some(Text("李明, A")),
  )
  assert_true(
    try {
      ignore(f.records_from_csv("customer\n\uFEFF李"))
      false
    } catch {
      _ => true
    },
  )
  assert_true(
    try {
      ignore(f.validate({ "customer": Text("李") }))
      false
    } catch {
      _ => true
    },
  )
}
