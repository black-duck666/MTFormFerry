///|
test "reject broken font without changing form" {
  let f = Form::open(text_fixture(), font=b"bad")
  assert_true(
    try {
      ignore(f.fill({ "customer": Text("中文") }))
      false
    } catch {
      _ => true
    },
  )
  assert_eq(f.value("customer"), None)
}

///|
test "use advance widths to wrap and reject missing glyphs" {
  let face : Face = {
    data: b"",
    glyphs: Map([(20013, (1, 1000)), (65, (2, 500))]),
    bbox: [0, 0, 1000, 1000],
    ascent: 800,
    descent: -200,
    file: None,
  }
  let ops = face.layout("中AA", 22, 40, 12, true, 0, false)
  assert_true(ops.contains("<00010002>"))
  assert_true(ops.contains("<0002>"))
  assert_true(
    try {
      ignore(face.layout("中AA", 22, 40, 12, false, 0, false))
      false
    } catch {
      _ => true
    },
  )
  assert_true(
    face.layout("中AA", 22, 40, 12, false, 0, true).contains("<000100020002>"),
  )
  let doc = @pdf.pdf_read_document_from_bytes(text_fixture())
  assert_true(
    try {
      ignore(face.embed_labels(doc, ["中文"]))
      false
    } catch {
      _ => true
    },
  )
}
