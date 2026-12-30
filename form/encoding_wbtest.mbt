///|
test "malformed PDF and FDF values identify the field and UTF-16BE failure" {
  let template = Form::open(text_fixture())
  for
    (data, reason) in [
      (b"\xfe\xff\x00", "odd byte count"),
      (b"\xfe\xff\xd8\x00", "unpaired surrogate"),
      (b"\xfe\xff\xdc\x01", "unpaired surrogate"),
    ] {
    let doc = @pdf.pdf_read_document_from_bytes(text_fixture())
    doc.add_object_given_number(
      8,
      doc.direct(PdfIndirect(8)).add_dict_entry(name("V"), PdfString(data)),
    )
    let pdf = Form::open(@pdf.pdf_write_document(doc))
    let err = try {
      ignore(pdf.values_json())
      ""
    } catch {
      e => e.to_string()
    }
    assert_true(err.contains("PDF field customer /V") && err.contains(reason))
    let d = @pdf.pdf_document_empty()
    d.set_version(1, 2)
    let fields = fdf_tree([(["customer"], PdfString(data))], 0)
    let root = d.add_object(
      PdfDictionary([
        (name("FDF"), PdfDictionary([(name("Fields"), PdfArray(fields))])),
      ]),
    )
    d.set_root(root)
    d.set_trailer_dict(PdfDictionary([(name("Root"), PdfIndirect(root))]))
    let bytes = fdf_header(@pdf.pdf_write_document(d), b"%FDF-1.2")
    let err = try {
      ignore(template.values_from_fdf(bytes))
      ""
    } catch {
      e => e.to_string()
    }
    assert_true(err.contains("FDF field customer /V") && err.contains(reason))
  }
  assert_eq(text(PdfString(b"\xfe\xff\xd8\x40\xdc\x00")), "𠀀")
  ignore(template.fill({ "customer": Text("Still usable") }))
}
