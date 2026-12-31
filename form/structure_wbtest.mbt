///|
test "parent must point back to the owner of each field and widget" {
  for widget in [false, true] {
    let d = @pdf.pdf_read_document_from_bytes(
      if widget {
        radio_fixture()
      } else {
        text_fixture()
      },
    )
    let obj = d
      .direct(PdfIndirect(8))
      .remove_dict_entry(name("Parent"))
      .remove_dict_entry(name("MaxLen"))
    let owner = if widget { 5 } else { 9 }
    if !widget {
      d.add_object_given_number(
        9,
        PdfDictionary([
          (name("T"), PdfString(b"store")),
          (name("MaxLen"), PdfInteger(2)),
          (name("Kids"), PdfArray([PdfIndirect(8)])),
        ]),
      )
      d.add_object_given_number(
        4,
        PdfDictionary([
          (name("Fields"), PdfArray([PdfIndirect(5), PdfIndirect(9)])),
        ]),
      )
    }
    for
      link in [
        None,
        Some(@syntax.PdfObject::PdfIndirect(3)),
        Some(PdfIndirect(8)),
        Some(PdfInteger(owner)),
      ] {
      d.add_object_given_number(
        8,
        match link {
          None => obj
          Some(p) => obj.add_dict_entry(name("Parent"), p)
        },
      )
      let error = try {
        ignore(Form::open(@pdf.pdf_write_document(d)))
        ""
      } catch {
        e => e.to_string()
      }
      assert_true(
        error.contains("/Parent") &&
        error.contains(if widget { "answer" } else { "store.customer" }),
      )
    }
    d.add_object_given_number(
      8,
      obj.add_dict_entry(name("Parent"), PdfIndirect(owner)),
    )
    let f = Form::open(@pdf.pdf_write_document(d))
    if !widget {
      assert_eq(f.validate({ "store.customer": Text("ABC") }).length(), 1)
      ignore(f.fill({ "store.customer": Text("AB") }))
    }
  }
}

///|
test "top level fields cannot inherit from an unrelated object" {
  let d = @pdf.pdf_read_document_from_bytes(text_fixture())
  d.add_object_given_number(
    8,
    d.direct(PdfIndirect(8)).add_dict_entry(name("Parent"), PdfIndirect(5)),
  )
  assert_true(
    try {
      ignore(Form::open(@pdf.pdf_write_document(d)))
      false
    } catch {
      e => e.to_string().contains("/Parent")
    },
  )
}

///|
test "a standalone widget cannot hide another child tree" {
  let d = @pdf.pdf_read_document_from_bytes(radio_fixture())
  d.add_object_given_number(
    8,
    d
    .direct(PdfIndirect(8))
    .add_dict_entry(name("Kids"), PdfArray([PdfIndirect(9)])),
  )
  assert_true(
    try {
      ignore(Form::open(@pdf.pdf_write_document(d)))
      false
    } catch {
      e => e.to_string().contains("widget 8 cannot own /Kids")
    },
  )
}

///|
test "inherited limits apply to retained values and permit local repairs" {
  let d = @pdf.pdf_read_document_from_bytes(text_fixture())
  d.add_object_given_number(
    8,
    d
    .direct(PdfIndirect(8))
    .remove_dict_entry(name("MaxLen"))
    .add_dict_entry(name("Parent"), PdfIndirect(9)),
  )
  d.add_object_given_number(
    9,
    PdfDictionary([
      (name("T"), PdfString(b"origin")),
      (name("MaxLen"), PdfInteger(2)),
      (name("V"), PdfString(b"Busan")),
      (name("Ff"), PdfInteger(2)),
      (name("Kids"), PdfArray([PdfIndirect(8)])),
    ]),
  )
  d.add_object_given_number(
    4,
    PdfDictionary([(name("Fields"), PdfArray([PdfIndirect(9)]))]),
  )
  let f = Form::open(@pdf.pdf_write_document(d))
  let issues = f.validate({}, complete=true)
  assert_eq(issues.length(), 1)
  assert_eq(issues[0].field, "origin.customer")
  assert_true(issues[0].message.contains("MaxLen"))
  let repaired = Form::open(
    f.fill({ "origin.customer": Text("KR") }, complete=true),
  )
  assert_eq(repaired.missing_required(), [])
  assert_eq(f.value("origin.customer"), Some(Text("Busan")))
}

///|
test "broken options identify the field, one-based index and string role" {
  let bad = @syntax.PdfObject::PdfString(b"\xfe\xff\xd8\x00")
  for
    (invalid, role) in [
      (bad, "value"),
      (PdfArray([bad, PdfString(b"Label")]), "export"),
      (PdfArray([PdfString(b"id"), bad]), "label"),
    ] {
    let d = @pdf.pdf_read_document_from_bytes(dropdown_fixture())
    d.add_object_given_number(
      8,
      d
      .direct(PdfIndirect(8))
      .add_dict_entry(name("Opt"), PdfArray([PdfString(b"OK"), invalid])),
    )
    let f = Form::open(@pdf.pdf_write_document(d))
    let error = try {
      ignore(f.schema_json())
      ""
    } catch {
      e => e.to_string()
    }
    assert_true(
      error.contains("customer") &&
      error.contains("/Opt[2]") &&
      error.contains(role) &&
      error.contains("UTF-16BE"),
    )
    let issues = f.validate({ "customer": Selected("OK") })
    assert_true(issues[0].message.contains("/Opt[2]"))
  }
}
