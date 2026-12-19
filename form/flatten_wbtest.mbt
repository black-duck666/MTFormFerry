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
