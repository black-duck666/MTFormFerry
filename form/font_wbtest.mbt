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
    resource: None,
    subset: true,
    cids: Map([]),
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

///|
test "embedding rights separate full-file only from prohibited embedding" {
  for rights in [0, 8] {
    assert_true(allow_subset(rights))
    assert_false(allow_subset(rights | 0x100))
  }
  for rights in [2, 4, 0x102, 0x200, 0x208] {
    assert_true(
      try {
        ignore(allow_subset(rights))
        false
      } catch {
        _ => true
      },
    )
  }
  assert_eq(subset_name(b"", 0), "AAAAAA+FerryTrueType")
  assert_eq(subset_name(b"/AAAAAA+Old", 0), "BAAAAA+FerryTrueType")
}

///|
test "one shared font maps two characters to one outline with distinct extraction codes" {
  let doc = @pdf.pdf_read_document_from_bytes(text_fixture())
  let face : Face = {
    data: b"full program",
    glyphs: Map([(20013, (513, 900)), (25991, (513, 900))]),
    bbox: [0, 0, 1000, 1000],
    ascent: 800,
    descent: -200,
    resource: None,
    subset: false,
    cids: Map([]),
  }
  let resource = face.embed_labels(doc, ["文"])
  assert_eq(face.embed_labels(doc, ["中文"]), resource)
  assert_true(
    face.layout("中文", 30, 40, 12, false, 0, false).contains("<00020001>"),
  )
  face.finish(doc, b"")
  let font = doc.direct(PdfIndirect(resource))
  let cmap = @utf8.decode(get(doc, font, "ToUnicode").unwrap().stream_bytes())
  assert_true(cmap.contains("<0001> <6587>"))
  assert_true(cmap.contains("<0002> <4e2d>"))
  guard get(doc, font, "DescendantFonts") is Some(PdfArray([child])) else {
    fail("missing descendant")
  }
  let cid = doc.direct(child)
  assert_eq(
    get(doc, cid, "CIDToGIDMap").unwrap().stream_bytes(),
    b"\x00\x00\x02\x01\x02\x01",
  )
  assert_eq(
    get(doc, cid, "W"),
    Some(
      PdfArray([PdfInteger(1), PdfArray([PdfInteger(900), PdfInteger(900)])]),
    ),
  )
  let desc = get(doc, cid, "FontDescriptor").unwrap()
  assert_eq(get(doc, desc, "FontFile2").unwrap().stream_bytes(), face.data)
}
