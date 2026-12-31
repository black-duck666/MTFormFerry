///|
fn stored_customer(flags : Int32, value : String, limit : Int32) -> Form raise {
  let d = @pdf.pdf_read_document_from_bytes(text_fixture())
  d.add_object_given_number(
    8,
    d
    .direct(PdfIndirect(8))
    .add_dict_entry(name("Ff"), PdfInteger(flags))
    .add_dict_entry(name("MaxLen"), PdfInteger(limit))
    .add_dict_entry(name("V"), PdfString(text_bytes(value))),
  )
  Form::open(@pdf.pdf_write_document(d))
}

///|
test "required existing text uses the same limits across every completion route" {
  for
    (flags, value, limit, reason) in [
      (12582914, "OK", 2, "flags"),
      (8194, "OK", 2, "flags"),
      (2, "ABC", 2, "MaxLen"),
      (3, "ABC", 2, "MaxLen"),
      (2, "X".repeat(4097), 5000, "4096"),
      (16777218, "A", 4097, "Comb"),
    ] {
    let f = stored_customer(flags, value, limit)
    let row : Map[String, Value] = { "approved": Checked(true) }
    assert_eq(f.validate(row), [])
    let issues = f.validate(row, complete=true)
    assert_eq(issues.length(), 1)
    assert_eq(issues[0].field, "customer")
    assert_true(issues[0].message.contains(reason))
    assert_true(
      try {
        ignore(f.missing_required())
        false
      } catch {
        e => e.to_string().contains(reason)
      },
    )
    assert_true(
      try {
        ignore(f.fill(row, complete=true))
        false
      } catch {
        e => e.to_string().contains(reason)
      },
    )
    assert_true(
      try {
        ignore(f.fill_batch([row], complete=true))
        false
      } catch {
        e => e.to_string().contains(reason)
      },
    )
    assert_true(
      try {
        ignore(f.deliver_batch([row]))
        false
      } catch {
        e => e.to_string().contains(reason)
      },
    )
    assert_true(
      try {
        ignore(f.lock(["approved"], complete=true))
        false
      } catch {
        e => e.to_string().contains(reason)
      },
    )
    assert_true(
      try {
        ignore(f.reset(["approved"], complete=true))
        false
      } catch {
        e => e.to_string().contains(reason)
      },
    )
    assert_eq(f.value("customer"), Some(Text(value)))
  }
}

///|
test "corrected candidates replace invalid stored text and valid locked text needs no font" {
  let f = stored_customer(2, "ABC", 2)
  let fix : Map[String, Value] = { "customer": Text("AB") }
  assert_eq(f.validate(fix, complete=true), [])
  let done = Form::open(f.fill(fix, complete=true))
  assert_eq(done.value("customer"), Some(Text("AB")))
  assert_eq(done.missing_required(), [])
  let locked = stored_customer(3, "杭州", 2)
  assert_eq(locked.missing_required(), [])
  assert_eq(locked.validate({}, complete=true), [])
  ignore(locked.fill({ "approved": Checked(true) }, complete=true))
  assert_eq(stored_customer(2, "", 2).missing_required(), ["customer"])
}

///|
test "required widget must be visible and occur on exactly one page" {
  for
    mode in [
      "hidden", "no-view", "detached", "duplicate", "optional-content", "zero-area",
    ] {
    let d = @pdf.pdf_read_document_from_bytes(required_fixture())
    let w = d.direct(PdfIndirect(8))
    let page = d.direct(PdfIndirect(3))
    match mode {
      "detached" | "duplicate" => {
        let a : Array[@syntax.PdfObject] = [PdfIndirect(5)]
        if mode == "duplicate" {
          a.push(PdfIndirect(8))
          a.push(PdfIndirect(8))
        }
        d.add_object_given_number(
          3,
          page.add_dict_entry(name("Annots"), PdfArray(a)),
        )
      }
      "optional-content" =>
        d.add_object_given_number(
          8,
          w.add_dict_entry(name("OC"), PdfDictionary([])),
        )
      "zero-area" =>
        d.add_object_given_number(
          8,
          w.add_dict_entry(
            name("Rect"),
            @syntax.pdf_parse_object_from_bytes(b"[10 10 10 20]"),
          ),
        )
      _ =>
        d.add_object_given_number(
          8,
          w.add_dict_entry(
            name("F"),
            PdfInteger(if mode == "hidden" { 6 } else { 36 }),
          ),
        )
    }
    let form = Form::open(@pdf.pdf_write_document(d))
    let row : Map[String, Value] = {
      "customer": Text("Harbor"),
      "approved": Checked(true),
    }
    let issues = form.validate(row, complete=true)
    assert_eq(issues.length(), 1)
    assert_eq(issues[0].field, "customer")
    assert_true(
      try {
        ignore(form.fill(row, complete=true))
        false
      } catch {
        e => e.to_string().contains("customer")
      },
    )
    if mode != "zero-area" {
      let draft = Form::open(form.fill(row))
      assert_true(
        try {
          ignore(draft.missing_required())
          false
        } catch {
          e => e.to_string().contains("widget 8")
        },
      )
    }
  }
}

///|
test "print preflight distinguishes screen-only, incomplete and printable documents" {
  let row : Map[String, Value] = {
    "customer": Text("Depot"),
    "approved": Checked(true),
  }
  let template = Form::open(required_fixture())
  assert_true(
    try {
      template.check_print()
      false
    } catch {
      e => e.to_string().contains("missing required")
    },
  )
  let done = Form::open(template.fill(row, complete=true))
  let before = done.flatten()
  done.check_print()
  assert_eq(done.flatten(), before)
  let d = @pdf.pdf_read_document_from_bytes(required_fixture())
  d.add_object_given_number(
    8,
    d.direct(PdfIndirect(8)).remove_dict_entry(name("F")),
  )
  let screen = Form::open(@pdf.pdf_write_document(d))
  assert_eq(screen.validate(row, complete=true), [])
  let live = Form::open(screen.fill(row, complete=true))
  assert_eq(live.missing_required(), [])
  assert_true(
    try {
      live.check_print()
      false
    } catch {
      e => e.to_string().contains("customer: widget 8 is not printable")
    },
  )
  ignore(live.flatten())
}
