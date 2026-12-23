///|
test "flatten selects checked appearance and preserves unrelated annotations and resources" {
  let doc = @pdf.pdf_read_document_from_bytes(
    Form::open(fixture()).fill({ "approved": Checked(true) }),
  )
  doc.add_object_given_number(
    8,
    PdfDictionary([
      (name("Subtype"), PdfNameObject(name("Text"))),
      (name("Contents"), PdfString(b"note")),
    ]),
  )
  let page = doc
    .direct(PdfIndirect(3))
    .add_dict_entry(name("Annots"), PdfArray([PdfIndirect(5), PdfIndirect(8)]))
    .add_dict_entry(
      name("Resources"),
      PdfDictionary([
        (name("XObject"), PdfDictionary([(name("Ferry5"), PdfIndirect(6))])),
      ]),
    )
  doc.add_object_given_number(3, page)
  let f = Form::open(@pdf.pdf_write_document(doc))
  let result = f.flatten()
  assert_eq(f.flatten(), result)
  assert_eq(f.value("approved"), Some(Checked(true)))
  let d = @pdf.pdf_read_document_from_bytes(result)
  assert_true(get(d, d.catalog(), "AcroForm") is None)
  let p = d.direct(PdfIndirect(3))
  assert_eq(get(d, p, "Annots"), Some(PdfArray([PdfIndirect(8)])))
  let x = get(d, get(d, p, "Resources").unwrap(), "XObject").unwrap()
  assert_eq(x.lookup_immediate(name("Ferry5")), Some(PdfIndirect(6)))
  assert_eq(x.lookup_immediate(name("Ferry5X")), Some(PdfIndirect(7)))
  guard get(d, p, "Contents") is Some(PdfArray(a)) else {
    fail("missing content")
  }
  assert_true(
    @utf8.decode(d.direct(a[1]).stream_bytes()).contains("/Ferry5X Do"),
  )
}

///|
test "missing appearance and repeated widgets fail without spoiling a retry" {
  let f = Form::open(text_fixture())
  assert_true(
    try {
      ignore(f.flatten())
      false
    } catch {
      _ => true
    },
  )
  ignore(Form::open(f.fill({ "customer": Text("retry") })).flatten())
  for ids in [[5, 5], []] {
    let d = @pdf.pdf_read_document_from_bytes(fixture())
    d.add_object_given_number(
      3,
      d
      .direct(PdfIndirect(3))
      .add_dict_entry(
        name("Annots"),
        PdfArray(ids.map(i => @syntax.PdfIndirect(i))),
      ),
    )
    let bad = Form::open(@pdf.pdf_write_document(d))
    assert_true(
      try {
        ignore(bad.flatten())
        false
      } catch {
        _ => true
      },
    )
  }
}

///|
test "four transformed corners cover rotation, reflection, translation and shear" {
  let bounds = (2.0, 3.0, 20.0, 10.0)
  assert_eq(
    transformed_bounds(bounds, [0, 1, -1, 0, 30, -4]),
    (17.0, -2.0, 10.0, 20.0),
  )
  assert_eq(
    transformed_bounds(bounds, [-2, 0, 0, 3, 5, 6]),
    (-39.0, 15.0, 40.0, 30.0),
  )
  assert_eq(
    transformed_bounds(bounds, [1, 1, -1, 1, 0, 0]),
    (-11.0, 5.0, 30.0, 30.0),
  )
  for matrix in [[1.0, 2, 2, 4, 0, 0], [0.0, 0, 0, 0, 0, 0], [1.0, 0, 0, 1, 2]] {
    assert_true(
      try {
        ignore(transformed_bounds(bounds, matrix))
        false
      } catch {
        _ => true
      },
    )
  }
}

///|
fn rotated_fixture(matrix : String) -> Form raise {
  let doc = @pdf.pdf_read_document_from_bytes(fixture())
  guard doc.direct(PdfIndirect(6)) is PdfStreamObject(s) else {
    fail("missing widget stream")
  }
  let dict = s.dictionary
    .add_dict_entry(
      name("BBox"),
      @syntax.pdf_parse_object_from_bytes(b"[2 3 22 13]"),
    )
    .add_dict_entry(
      name("Matrix"),
      @syntax.pdf_parse_object_from_bytes(@utf8.encode(matrix)),
    )
  doc.add_object_given_number(6, @syntax.pdf_stream(dict, s.data))
  Form::open(@pdf.pdf_write_document(doc))
}

///|
test "flatten positions rotated stream once and rejects singular or malformed matrices by field" {
  let f = rotated_fixture("[0 1 -1 0 30 -4]")
  let bytes = f.flatten()
  let doc = @pdf.pdf_read_document_from_bytes(bytes)
  guard get(doc, doc.direct(PdfIndirect(3)), "Contents")
    is Some(PdfArray([_, last])) else {
    fail("missing content")
  }
  assert_true(
    @utf8.decode(doc.direct(last).stream_bytes()).contains(
      "2 0 0 1 -14 22 cm /Ferry5 Do",
    ),
  )
  for bad in ["[1 2 2 4 5 6]", "[1 0 2]", "[0 1 0 0 (x) 0]"] {
    let rejected = rotated_fixture(bad)
    assert_true(
      try {
        ignore(rejected.flatten())
        false
      } catch {
        e => e.to_string().contains("approved")
      },
    )
  }
  assert_eq(f.flatten(), bytes)
}

///|
test "existing multiline CR survives inspection for flattening only" {
  let raw = @syntax.PdfString(b"a\rb\r\nc")
  assert_eq(read_text_value(raw, true, existing_breaks=true), "a\rb\r\nc")
  assert_true(
    try {
      ignore(read_text_value(raw, true))
      false
    } catch {
      _ => true
    },
  )
  assert_true(
    try {
      ignore(read_text_value(PdfString(b"a\tb"), true, existing_breaks=true))
      false
    } catch {
      _ => true
    },
  )
}
