///|
test "encoded budgets are inclusive and report the first overflowing record" {
  for size in [33554431, 33554432] {
    check_output_size(size)
  }
  assert_true(
    try {
      check_output_size(33554433)
      false
    } catch {
      e => e.to_string().contains("33554433")
    },
  )
  assert_eq(add_to_batch(33554432L, 33554431, 2), 67108863L)
  assert_eq(add_to_batch(33554432L, 33554432, 2), 67108864L)
  assert_true(
    try {
      ignore(add_to_batch(67108863L, 2, 4))
      false
    } catch {
      e => e.to_string().contains("record 4")
    },
  )
}

///|
test "readback detects unrelated value changes, flags, identity and missing artwork" {
  let f = Form::open(text_fixture())
  let bytes = f.fill({ "customer": Text("Ada") })
  let d = @pdf.pdf_read_document_from_bytes(bytes)
  let text = d.direct(PdfIndirect(8))
  let button = d.direct(PdfIndirect(5))
  let expect : Map[String, Value?] = { "customer": Some(Text("Ada")) }
  for
    wrong in [
      text.add_dict_entry(name("V"), PdfString(b"Ada!")),
      text.add_dict_entry(name("T"), PdfString(b"other")),
      text.add_dict_entry(name("Ff"), PdfInteger(1)),
      text.remove_dict_entry(name("AP")),
    ] {
    d.add_object_given_number(8, wrong)
    let bad = Form::open(@pdf.pdf_write_document(d))
    assert_true(
      try {
        f.verify_fields(bad, expect, Map([]), false)
        false
      } catch {
        e => e.to_string().contains("customer")
      },
    )
  }
  d.add_object_given_number(8, text)
  d.add_object_given_number(
    5,
    button.add_dict_entry(name("V"), PdfNameObject(name("Yes"))),
  )
  let bad = Form::open(@pdf.pdf_write_document(d))
  assert_true(
    try {
      f.verify_fields(bad, expect, Map([]), false)
      false
    } catch {
      e => e.to_string().contains("approved")
    },
  )
  expect["approved"] = Some(Checked(true))
  assert_true(
    try {
      f.verify_fields(bad, expect, Map([]), false)
      false
    } catch {
      e => e.to_string().contains("appearance disagree")
    },
  )
  assert_eq(f.fill({ "customer": Text("Ada") }), bytes)
}

///|
test "mixed batch diagnostics identify the failing record and preserve subsequent results" {
  let f = Form::open(text_fixture())
  let row : Map[String, Value] = { "customer": Text("Valid") }
  let baseline = f.fill(row)
  for i in 0..<3 {
    let records = Array::make(3, row)
    records[i] = { "customer": Text("Z".repeat(31)) }
    assert_true(
      try {
        ignore(f.fill_batch(records))
        false
      } catch {
        e =>
          e.to_string().contains("record \{i+1}:") &&
          e.to_string().contains("customer")
      },
    )
    assert_eq(f.fill_batch([row]), [baseline])
  }
}
