///|
fn localized_choices(multi : Bool, chinese_labels : Bool) -> Bytes raise {
  let doc = @pdf.pdf_read_document_from_bytes(
    if multi {
      multi_fixture()
    } else {
      dropdown_fixture()
    },
  )
  let label = if chinese_labels { text_bytes("普通") } else { b"Standard" }
  let options = @syntax.PdfArray([
    PdfArray([PdfString(text_bytes("东")), PdfString(label)]),
    PdfArray([PdfString(text_bytes("西")), PdfString(label)]),
  ])
  let one = @syntax.PdfString(text_bytes("东"))
  let choice = doc
    .direct(PdfIndirect(8))
    .add_dict_entry(name("T"), PdfString(text_bytes("站点")))
    .add_dict_entry(name("Opt"), options)
    .add_dict_entry(name("DV"), if multi { PdfArray([one]) } else { one })
    .add_dict_entry(name("Parent"), PdfIndirect(9))
  doc.add_object_given_number(8, choice)
  doc.add_object_given_number(
    9,
    PdfDictionary([
      (name("T"), PdfString(text_bytes("申请"))),
      (name("Kids"), PdfArray([PdfIndirect(8)])),
    ]),
  )
  doc.add_object_given_number(
    4,
    PdfDictionary([(name("Fields"), PdfArray([PdfIndirect(5), PdfIndirect(9)]))]),
  )
  @pdf.pdf_write_document(doc)
}

///|
test "same display labels preserve the selected export and index across JSON CSV FDF and reset" {
  let f = Form::open(localized_choices(false, false))
  let key = "申请.站点"
  assert_eq(f.choice_options(key), [("东", "Standard"), ("西", "Standard")])
  let row = f.records_from_csv("申请.站点\n西")[0]
  assert_eq(row, values_from_text("{\"申请.站点\":{\"select\":\"西\"}}"))
  let written = f.fill(row)
  let result = Form::open(written)
  assert_eq(result.value(key), Some(Selected("西")))
  assert_eq(
    get(result.document, result.controls[1].object, "I"),
    Some(PdfArray([PdfInteger(1)])),
  )
  assert_eq(values_from_json(result.values_json()).get(key), row.get(key))
  let imported = f.values_from_fdf(result.values_fdf())
  assert_eq(imported.get(key), row.get(key))
  assert_eq(Form::open(f.fill(imported)).value(key), row.get(key))
  assert_eq(Form::open(result.reset([key])).value(key), Some(Selected("东")))
  assert_true(
    try {
      ignore(f.fill({ "申请.站点": Selected("Standard") }))
      false
    } catch {
      _ => true
    },
  )
  assert_eq(f.fill(row), written)
}

///|
test "Chinese multiselect arrays preserve option order and reject ambiguous input" {
  let f = Form::open(localized_choices(true, false))
  let key = "申请.站点"
  let row = f.records_from_csv("申请.站点\n\"[\"\"东\"\",\"\"西\"\"]\"")[0]
  let result = Form::open(f.fill_batch([row], complete=true)[0])
  assert_eq(result.value(key), Some(Selections(["东", "西"])))
  assert_eq(f.values_from_fdf(result.values_fdf()).get(key), row.get(key))
  assert_eq(
    Form::open(result.reset([key])).value(key),
    Some(Selections(["东"])),
  )
  assert_eq(
    Form::open(result.fill({ "申请.站点": Selections([]) })).value(key),
    None,
  )
  for
    bad in [
      "\"[\"\"西\"\",\"\"东\"\"]\"", "\"[\"\"西\"\",\"\"西\"\"]\"", "[null]",
      "{}",
    ] {
    assert_true(
      try {
        ignore(f.records_from_csv("申请.站点\n[]\n" + bad))
        false
      } catch {
        e => e.to_string().contains("record 2") && e.to_string().contains(key)
      },
    )
  }
}

///|
test "inspect Chinese labels without a font but require coverage before painting even unselected rows" {
  let f = Form::open(localized_choices(true, true))
  assert_eq(f.choice_options("申请.站点"), [
    ("东", "普通"),
    ("西", "普通"),
  ])
  assert_true(f.schema_json().stringify().contains("普通"))
  for v in [Selections([]), Selections(["东"])] {
    let issues = f.validate({ "申请.站点": v })
    assert_eq(issues.length(), 1)
    assert_eq(issues[0].field, "申请.站点")
    assert_true(issues[0].message.contains("font"))
  }
}

///|
test "mixed list rows use measured widths for all glyphs and preserve selection" {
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
  let drawing = list_drawing(["中A", "A"], [1], 22, 40, 12, Some(face))
  assert_true(drawing.contains("<00010002> Tj"))
  assert_true(drawing.contains("<0002> Tj"))
  assert_eq(drawing.split("0.85 g").to_array().length(), 2)
  assert_true(
    try {
      ignore(list_drawing(["中A", "A"], [1], 21, 40, 12, Some(face)))
      false
    } catch {
      _ => true
    },
  )
  assert_true(
    try {
      ignore(list_drawing(["中", "文"], [0], 22, 40, 12, Some(face)))
      false
    } catch {
      _ => true
    },
  )
}

///|
test "same leaf names under distinct Chinese parents stay independent through FDF" {
  let doc = @pdf.pdf_read_document_from_bytes(text_fixture())
  for (id, parent, key) in [(5, 9, "甲"), (8, 10, "乙")] {
    doc.add_object_given_number(
      id,
      doc
      .direct(PdfIndirect(id))
      .add_dict_entry(name("T"), PdfString(text_bytes("结果")))
      .add_dict_entry(name("Parent"), PdfIndirect(parent)),
    )
    doc.add_object_given_number(
      parent,
      PdfDictionary([
        (name("T"), PdfString(text_bytes(key))),
        (name("Kids"), PdfArray([PdfIndirect(id)])),
      ]),
    )
  }
  doc.add_object_given_number(
    4,
    PdfDictionary([
      (name("Fields"), PdfArray([PdfIndirect(9), PdfIndirect(10)])),
    ]),
  )
  let f = Form::open(@pdf.pdf_write_document(doc))
  let inputs = f.records_from_csv("乙.结果,甲.结果\nOK,true")[0]
  let pdf = f.fill(inputs)
  let filled = Form::open(pdf)
  assert_eq(filled.value("甲.结果"), Some(Checked(true)))
  assert_eq(filled.value("乙.结果"), Some(Text("OK")))
  assert_eq(f.fill(f.values_from_fdf(filled.values_fdf())), pdf)
  assert_true(
    try {
      ignore(f.fill({ "结果": Text("OK") }))
      false
    } catch {
      _ => true
    },
  )
  doc.add_object_given_number(
    10,
    doc
    .direct(PdfIndirect(10))
    .add_dict_entry(name("T"), PdfString(text_bytes("甲"))),
  )
  assert_true(
    try {
      ignore(Form::open(@pdf.pdf_write_document(doc)))
      false
    } catch {
      e => e.to_string().contains("duplicate field name")
    },
  )
}

///|
test "reject malformed UTF-16 names, embedded separators and duplicate decoded exports" {
  let doc = @pdf.pdf_read_document_from_bytes(dropdown_fixture())
  let choice = doc.direct(PdfIndirect(8))
  for
    bad in [
      b"\xfe\xff\xd8\x00",
      b"\xfe\xff\x01",
      b"\xfe\xff\x00\x09",
      text_bytes("申请.配送"),
      b"",
    ] {
    doc.add_object_given_number(
      8,
      choice.add_dict_entry(name("T"), PdfString(bad)),
    )
    assert_true(
      try {
        ignore(Form::open(@pdf.pdf_write_document(doc)))
        false
      } catch {
        _ => true
      },
    )
  }
  doc.add_object_given_number(
    8,
    choice.add_dict_entry(
      name("Opt"),
      PdfArray([PdfString(b"A"), PdfString(b"\xfe\xff\x00A")]),
    ),
  )
  let f = Form::open(@pdf.pdf_write_document(doc))
  assert_true(
    try {
      ignore(f.choice_options(f.controls[1].info.name))
      false
    } catch {
      e => e.to_string().contains("repeated option export")
    },
  )
}
