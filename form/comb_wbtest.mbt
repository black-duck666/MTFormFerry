///|
fn comb_fixture() -> Bytes raise {
  let d = @pdf.pdf_read_document_from_bytes(text_fixture())
  d.add_object_given_number(
    8,
    d
    .direct(PdfIndirect(8))
    .add_dict_entry(name("Ff"), PdfInteger(16777216))
    .add_dict_entry(name("MaxLen"), PdfInteger(8)),
  )
  @pdf.pdf_write_document(d)
}

///|
test "Comb preserves viewer flags through validation, delivery and readback" {
  let doc = @pdf.pdf_read_document_from_bytes(comb_fixture())
  let field = doc.direct(PdfIndirect(8))
  let row : Map[String, Value] = { "customer": Text("A123") }
  for flags in [16777216, 20971520, 25165824, 29360128] {
    for alignment in [0, 1, 2] {
      doc.add_object_given_number(
        8,
        field
        .add_dict_entry(name("Ff"), PdfInteger(flags))
        .add_dict_entry(name("Q"), PdfInteger(alignment)),
      )
      let form = Form::open(@pdf.pdf_write_document(doc))
      assert_true(
        form.schema_json()
        is {
          "fields": Array(
            [_, { "comb": True, "supported": True, "writable": True, .. }],
          ),
          ..
        },
      )
      assert_eq(form.validate(row).length(), 0)
      let pair = form.deliver_batch([row])[0]
      let saved = Form::open(pair.editable)
      assert_eq(saved.controls[1].flags, flags)
      assert_eq(saved.value("customer"), Some(Text("A123")))
      assert_eq(saved.flatten(), pair.flattened)
    }
  }
}

///|
test "Comb rejects incompatible or unknown flags even with both viewer bits set" {
  let doc = @pdf.pdf_read_document_from_bytes(comb_fixture())
  let field = doc.direct(PdfIndirect(8))
  for bit in [4096, 8192, 1048576, 33554432, 67108864] {
    let flags = 29360128 | bit
    doc.add_object_given_number(
      8,
      field.add_dict_entry(name("Ff"), PdfInteger(flags)),
    )
    let form = Form::open(@pdf.pdf_write_document(doc))
    assert_true(
      form.schema_json()
      is {
        "fields": Array([_, { "supported": False, "writable": False, .. }]),
        ..
      },
    )
    let issues = form.validate({ "customer": Text("X") })
    assert_eq(issues.length(), 1)
    assert_true(issues[0].message.contains("/Ff \{flags}"))
  }
}

///|
test "comb stores exact text and places each escaped glyph in a separate cell" {
  let f = Form::open(comb_fixture())
  let value = "A (B)\\"
  let bytes = f.fill({ "customer": Text(value) })
  let result = Form::open(bytes)
  assert_eq(result.value("customer"), Some(Text(value)))
  let ap = get(result.document, result.controls[1].object, "AP").unwrap()
  let operators = @utf8.decode(
    get(result.document, ap, "N").unwrap().stream_bytes(),
  )
  assert_eq(operators.split(" Tm ").to_array().length(), value.length() + 1)
  assert_true(operators.contains("(\\() Tj"))
  assert_eq(bytes, f.fill({ "customer": Text(value) }, fit_text=true))
  assert_eq(
    Form::open(f.fill({ "customer": Text("") })).value("customer"),
    Some(Text("")),
  )
  assert_true(
    try {
      ignore(f.fill({ "customer": Text("123456789") }))
      false
    } catch {
      _ => true
    },
  )
}

///|
test "comb alignment fitting and invalid flags are explicit" {
  assert_true(comb_layout("A", 3, 64.0, 12.0, 0, false).1.contains("8.4 3 Tm"))
  assert_true(comb_layout("A", 3, 64.0, 12.0, 1, false).1.contains("28.4 3 Tm"))
  assert_true(comb_layout("A", 3, 64.0, 12.0, 2, false).1.contains("48.4 3 Tm"))
  assert_eq(comb_layout("12345678", 8, 40.0, 12.0, 0, true).0, 7.5)
  let d = @pdf.pdf_read_document_from_bytes(comb_fixture())
  let original = d.direct(PdfIndirect(8))
  for
    field in [
      original.remove_dict_entry(name("MaxLen")),
      original.add_dict_entry(name("MaxLen"), PdfInteger(0)),
      original.add_dict_entry(name("Ff"), PdfInteger(16781312)),
    ] {
    d.add_object_given_number(8, field)
    assert_true(
      try {
        ignore(
          Form::open(@pdf.pdf_write_document(d)).fill({ "customer": Text("A") }),
        )
        false
      } catch {
        _ => true
      },
    )
  }
  ignore(Form::open(comb_fixture()).fill({ "customer": Text("FORM2026") }))
}
