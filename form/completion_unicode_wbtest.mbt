///|
test "required text treats Unicode spaces as missing and leaves content intact" {
  let d = @pdf.pdf_read_document_from_bytes(required_fixture())
  let base = d.direct(PdfIndirect(8))
  for s in ["", "　", " \n\u00a0\u3000", "\u2002\u202f\u205f", " 李　明 "] {
    d.add_object_given_number(
      8,
      base
      .add_dict_entry(name("Ff"), PdfInteger(4099))
      .add_dict_entry(name("V"), PdfString(text_bytes(s))),
    )
    let f = Form::open(@pdf.pdf_write_document(d))
    let row : Map[String, Value] = { "approved": Checked(true) }
    let missing = if s == " 李　明 " { [] } else { ["customer"] }
    assert_eq(f.validate(row, complete=true).map(i => i.field), missing)
    let draft = Form::open(f.fill(row))
    assert_eq(draft.missing_required(), missing)
    assert_eq(draft.value("customer"), Some(Text(s)))
    assert_eq(
      try {
        ignore(f.fill_batch([row], complete=true))
        true
      } catch {
        _ => false
      },
      missing.is_empty(),
    )
    assert_eq(
      try {
        ignore(draft.lock(["approved"], complete=true))
        true
      } catch {
        _ => false
      },
      missing.is_empty(),
    )
  }
}

///|
test "omitted, empty and null inputs remain distinct after completion checks" {
  let f = Form::open(
    Form::open(required_fixture()).fill({
      "approved": Checked(true),
      "customer": Text(" A B "),
    }),
  )
  assert_eq(
    Form::open(f.fill(values_from_text("{}"), complete=true)).value("customer"),
    Some(Text(" A B ")),
  )
  assert_eq(
    Form::open(f.fill(values_from_text("{\"customer\":\"\"}"))).value(
      "customer",
    ),
    Some(Text("")),
  )
  assert_true(
    try {
      ignore(values_from_text("{\"customer\":null}"))
      false
    } catch {
      _ => true
    },
  )
  assert_true(
    try {
      ignore(f.reset(["customer"], complete=true))
      false
    } catch {
      _ => true
    },
  )
  assert_eq(f.missing_required(), [])
}
