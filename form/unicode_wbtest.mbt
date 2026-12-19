///|
test "Unicode survives PDF to FDF and JSON including supplementary characters" {
  let doc = @pdf.pdf_read_document_from_bytes(text_fixture())
  let s = "李明 / A-023 𠀀"
  doc.add_object_given_number(
    8,
    doc
    .direct(PdfIndirect(8))
    .add_dict_entry(name("V"), PdfString(text_bytes(s))),
  )
  let form = Form::open(@pdf.pdf_write_document(doc))
  assert_eq(form.value("customer"), Some(Text(s)))
  assert_eq(values_from_json(form.values_json()).get("customer"), Some(Text(s)))
  assert_eq(
    form.values_from_fdf(form.values_fdf()).get("customer"),
    Some(Text(s)),
  )
}

///|
test "reject invalid UTF16 and line breaks in single line values" {
  for v in [b"\xfe\xff\xd8\x00", b"\xfe\xff\x00", b"\xfe\xff\x00\x0a"] {
    assert_true(
      try {
        ignore(read_text_value(PdfString(v), false))
        false
      } catch {
        _ => true
      },
    )
  }
  assert_eq(
    read_text_value(PdfString(text_bytes("地址\n上海")), true),
    "地址\n上海",
  )
}
