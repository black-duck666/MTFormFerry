///|
fn replay_clear(
  bytes : Bytes,
  id : Int32,
  key : String,
  initial : Value,
  fdf : Bool,
) -> Unit raise {
  let doc = @pdf.pdf_read_document_from_bytes(bytes)
  let field = doc.direct(PdfIndirect(id))
  guard get(doc, field, "Ff") is Some(PdfInteger(flags)) else {
    fail("missing flags")
  }
  doc.add_object_given_number(
    id,
    field.add_dict_entry(name("Ff"), PdfInteger(flags | 2)),
  )
  let blank = Form::open(@pdf.pdf_write_document(doc))
  let template = Form::open(blank.fill(Map([(key, initial)]), complete=true))
  let cleared = Form::open(template.reset([key]))
  assert_eq(cleared.missing_required(), [key])
  let imported = if fdf {
    template.values_from_fdf(cleared.values_fdf())
  } else {
    values_from_text(cleared.values_json().stringify())
  }
  assert_eq(imported.get(key), Some(ClearSelection))
  assert_true(template.validate(imported).is_empty())
  assert_eq(template.validate(imported, complete=true)[0].field, key)
  assert_true(
    try {
      ignore(template.fill(imported, complete=true))
      false
    } catch {
      _ => true
    },
  )
  let replay = Form::open(template.fill(imported))
  assert_eq(replay.missing_required(), [key])
  assert_eq(replay.value(key), None)
  assert_eq(replay.values_json(), cleared.values_json())
  assert_eq(replay.values_fdf(), cleared.values_fdf())
  assert_eq(Form::open(template.fill(Map([]))).value(key), Some(initial))
}

///|
test "radio clear overrides a required preselection in JSON and FDF" {
  for fdf in [false, true] {
    replay_clear(radio_fixture(), 5, "answer", Selected("Yes"), fdf)
  }
}

///|
test "dropdown clear overrides a required preselection in JSON and FDF" {
  for fdf in [false, true] {
    replay_clear(dropdown_fixture(), 8, "customer", Selected("exp"), fdf)
  }
}

///|
test "list clear overrides a required preselection in JSON and FDF" {
  for fdf in [false, true] {
    replay_clear(list_fixture(), 8, "customer", Selected("Standard"), fdf)
  }
}

///|
test "multi clear overrides required preselections in JSON and FDF" {
  for fdf in [false, true] {
    replay_clear(
      multi_fixture(),
      8,
      "customer",
      Selections(["Standard", "exp"]),
      fdf,
    )
  }
}

///|
test "clear is explicit and restricted to writable choices" {
  for
    raw in [
      "{\"x\":{\"clear\":false}}", "{\"x\":{\"clear\":true,\"select\":\"A\"}}",
    ] {
    assert_true(
      try {
        ignore(values_from_text(raw))
        false
      } catch {
        _ => true
      },
    )
  }
  let form = Form::open(text_fixture())
  assert_eq(
    form
    .validate({ "customer": ClearSelection, "approved": ClearSelection })
    .length(),
    2,
  )
  let locked = Form::open(Form::open(dropdown_fixture()).lock(["customer"]))
  assert_true(
    try {
      ignore(locked.fill({ "customer": ClearSelection }))
      false
    } catch {
      _ => true
    },
  )
}
