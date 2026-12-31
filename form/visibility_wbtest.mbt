///|
fn expect_visibility_error(
  action : () -> Unit raise,
  reason : String,
) -> Unit raise {
  let message = try {
    action()
    ""
  } catch {
    e => e.to_string()
  }
  assert_true(
    message.contains("customer") && message.contains(reason),
    msg=message,
  )
}

///|
fn verify_visibility_failure(
  f : Form,
  v : Value,
  reason : String,
  optional~ : Bool = false,
) -> Unit raise {
  let row : Map[String, Value] = { "customer": v, "approved": Checked(true) }
  assert_eq(f.validate(row), [])
  let draft = Form::open(f.fill(row))
  assert_eq(draft.value("customer"), Some(v))
  let issues = f.validate(row, complete=true)
  if optional {
    assert_eq(issues, [])
    ignore(f.fill(row, complete=true))
  } else {
    assert_eq(issues.length(), 1)
    assert_eq(issues[0].field, "customer")
    assert_true(issues[0].message.contains(reason))
    expect_visibility_error(
      fn() raise { ignore(draft.missing_required()) },
      reason,
    )
    expect_visibility_error(
      fn() raise { ignore(f.fill(row, complete=true)) },
      reason,
    )
  }
  expect_visibility_error(fn() raise { draft.check_print() }, reason)
  expect_visibility_error(fn() raise { ignore(draft.flatten()) }, reason)
  expect_visibility_error(fn() raise { ignore(f.deliver_batch([row])) }, reason)
}

///|
test "page intersection accounts for inherited boxes, touching edges and explicit widget ownership" {
  for
    (id, key, raw, reason) in [
      (3, "CropBox", b"[0 0 300 60]", "/CropBox"),
      (2, "CropBox", b"[0 0 300 45]", "/CropBox"),
      (3, "MediaBox", b"[0 0 300 50]", "/MediaBox"),
      (3, "CropBox", b"[0 0 300]", "/CropBox"),
      (3, "CropBox", b"[0 0 300 0]", "/CropBox"),
      (8, "P", b"2 0 R", "/P must"),
      (8, "P", b"3", "/P must"),
    ] {
    let d = @pdf.pdf_read_document_from_bytes(required_fixture())
    // Isolate customer when the page box itself is malformed.
    d.add_object_given_number(
      3,
      d
      .direct(PdfIndirect(3))
      .replace_dict_entry(
        name("Annots"),
        PdfArray([PdfIndirect(8), PdfIndirect(5)]),
      ),
    )
    d.add_object_given_number(
      5,
      d.direct(PdfIndirect(5)).remove_dict_entry(name("Ff")),
    )
    d.add_object_given_number(
      id,
      d
      .direct(PdfIndirect(id))
      .add_dict_entry(name(key), @syntax.pdf_parse_object_from_bytes(raw)),
    )
    verify_visibility_failure(
      Form::open(@pdf.pdf_write_document(d)),
      Text("Casey"),
      reason,
    )
  }
}

///|
test "local page crop overrides inherited crop and positive overlap permits rotation" {
  for crop in [b"[0 0 300 61]", b"[300 90 0 0]"] {
    let d = @pdf.pdf_read_document_from_bytes(required_fixture())
    let page = d.direct(PdfIndirect(3))
    d.add_object_given_number(
      2,
      d
      .direct(PdfIndirect(2))
      .add_dict_entry(
        name("MediaBox"),
        @syntax.pdf_parse_object_from_bytes(b"[-10 -5 300 200]"),
      )
      .add_dict_entry(
        name("CropBox"),
        @syntax.pdf_parse_object_from_bytes(b"[0 0 300 40]"),
      ),
    )
    d.add_object_given_number(
      3,
      page
      .remove_dict_entry(name("MediaBox"))
      .add_dict_entry(name("Rotate"), PdfInteger(270))
      .add_dict_entry(
        name("CropBox"),
        @syntax.pdf_parse_object_from_bytes(crop),
      ),
    )
    d.add_object_given_number(
      8,
      d.direct(PdfIndirect(8)).add_dict_entry(name("P"), PdfIndirect(3)),
    )
    let f = Form::open(@pdf.pdf_write_document(d))
    let pair = f.deliver_batch([
        { "customer": Text("Casey"), "approved": Checked(true) },
      ])[0]
    Form::open(pair.editable).check_print()
  }
}

///|
test "optional widget page conflicts block static delivery while preserving drafts" {
  let d = @pdf.pdf_read_document_from_bytes(text_fixture())
  d.add_object_given_number(
    8,
    d.direct(PdfIndirect(8)).add_dict_entry(name("P"), PdfIndirect(2)),
  )
  verify_visibility_failure(
    Form::open(@pdf.pdf_write_document(d)),
    Text("Casey"),
    "/P must",
    optional=true,
  )
}

///|
test "selected labels must be visible for single and multiple choice delivery" {
  for
    (flags, value) in [
      (131074, Selected("exp")),
      (131072, Selected("exp")),
      (2, Selected("exp")),
      (2097154, Selections(["Standard", "exp"])),
    ] {
    let d = @pdf.pdf_read_document_from_bytes(
      if flags == 2 || flags == 2097154 {
        list_fixture()
      } else {
        dropdown_fixture()
      },
    )
    let field = d
      .direct(PdfIndirect(8))
      .add_dict_entry(name("Ff"), PdfInteger(flags))
    let options = @syntax.PdfArray([
      PdfString(b"Standard"),
      PdfArray([
        PdfString(b"exp"),
        PdfString(if flags == 131074 { b"" } else { b"  " }),
      ]),
    ])
    d.add_object_given_number(8, field.add_dict_entry(name("Opt"), options))
    let f = Form::open(@pdf.pdf_write_document(d))
    verify_visibility_failure(f, value, "/Opt[2]", optional=flags == 131072)
    let good : Value = if flags == 2097154 {
      Selections(["Standard"])
    } else {
      Selected("Standard")
    }
    let row : Map[String, Value] = { "customer": good }
    let baseline = f.deliver_batch([row])[0]
    expect_visibility_error(
      fn() raise { ignore(f.deliver_batch([row, { "customer": value }])) },
      "/Opt[2]",
    )
    assert_eq(f.deliver_batch([row])[0].flattened, baseline.flattened)
  }
}
