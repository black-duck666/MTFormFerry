///|
test "batch preserves record order, isolation and deterministic output" {
  let f = Form::open(text_fixture())
  let rows = records_from_text(
    "[{\"customer\":\"Ada\",\"approved\":true},{\"customer\":\"Grace\",\"approved\":false}]",
  )
  let bytes = f.fill_batch(rows)
  assert_eq(bytes.length(), 2)
  assert_eq(Form::open(bytes[0]).value("customer"), Some(Value::Text("Ada")))
  assert_eq(Form::open(bytes[1]).value("customer"), Some(Value::Text("Grace")))
  assert_eq(Form::open(bytes[0]).value("approved"), Some(Checked(true)))
  assert_eq(Form::open(bytes[1]).value("approved"), Some(Checked(false)))
  assert_eq(f.fill_batch(rows), bytes)
  assert_eq(f.value("customer"), None)
  assert_true(
    try {
      ignore(
        f.fill_batch([{ "customer": Text("Ada") }, { "missing": Checked(true) }]),
      )
      false
    } catch {
      _ => true
    },
  )
  assert_eq(f.fill_batch(rows), bytes)
}

///|
test "batch refuses empty, oversized, malformed and duplicate-key records" {
  for input in ["[]", "{}", "[null]", "[{\"a\":true,\"a\":false}]"] {
    assert_true(
      try {
        ignore(records_from_text(input))
        false
      } catch {
        _ => true
      },
    )
  }
  let f = Form::open(fixture())
  assert_true(
    try {
      ignore(f.fill_batch([]))
      false
    } catch {
      _ => true
    },
  )
  let records : Array[Map[String, Value]] = Array::make(33, {
    "approved": Checked(true),
  })
  assert_true(
    try {
      ignore(f.fill_batch(records))
      false
    } catch {
      _ => true
    },
  )
  assert_eq(
    f.fill_batch(Array::make(32, { "approved": Checked(true) })).length(),
    32,
  )
}

///|
test "paired printing checks every widget without rewriting template flags" {
  let row : Map[String, Value] = { "customer": Text("Ada") }
  for flag in [None, Some(0), Some(128), Some(132)] {
    let doc = @pdf.pdf_read_document_from_bytes(text_fixture())
    let widget = doc.direct(PdfIndirect(8))
    let updated = match flag {
      None => widget.remove_dict_entry(name("F"))
      Some(n) => widget.add_dict_entry(name("F"), PdfInteger(n))
    }
    doc.add_object_given_number(8, updated)
    let form = Form::open(@pdf.pdf_write_document(doc))
    let single = form.fill(row, complete=true)
    ignore(Form::open(single).flatten())
    if flag == Some(132) {
      assert_eq(form.deliver_batch([row])[0].editable, single)
    } else {
      assert_true(
        try {
          ignore(form.deliver_batch([row]))
          false
        } catch {
          e =>
            e.to_string().contains("record 1, static:") &&
            e.to_string().contains("customer: widget 8 is not printable")
        },
      )
      assert_eq(form.fill(row, complete=true), single)
    }
  }
}

///|
test "pair each completed record with a deterministic static copy of exactly that revision" {
  let form = Form::open(text_fixture())
  let rows = records_from_text(
    "[{\"customer\":\"A\",\"approved\":true},{\"customer\":\"B\",\"approved\":false}]",
  )
  let plain = form.fill_batch(rows, complete=true)
  let pairs = form.deliver_batch(rows)
  assert_eq(pairs.length(), 2)
  for i, pair in pairs {
    assert_eq(pair.record, i + 1)
    assert_eq(pair.editable, plain[i])
    assert_eq(pair.flattened, Form::open(plain[i]).flatten())
    assert_eq(pair.flattened[:plain[i].length()], plain[i][:])
    let doc = @pdf.pdf_read_document_from_bytes(pair.flattened)
    assert_true(get(doc, doc.catalog(), "AcroForm") is None)
  }
  assert_eq(form.deliver_batch(rows)[1].flattened, pairs[1].flattened)
  assert_eq(form.value("customer"), None)
}

///|
test "first middle and last record failures identify the stage and permit retry" {
  let form = Form::open(text_fixture())
  let row : Map[String, Value] = { "customer": Text("valid") }
  for i in 0..<3 {
    let rows = Array::make(3, row)
    for
      (invalid, stage) in [
        ({ "customer": Value::Text("x".repeat(31)) }, "editable"),
        ({}, "static"),
      ] {
      rows[i] = invalid
      assert_true(
        try {
          ignore(form.deliver_batch(rows))
          false
        } catch {
          e =>
            e
            .to_string()
            .contains("record " + (i + 1).to_string() + ", " + stage) &&
            e.to_string().contains("customer")
        },
      )
    }
    rows[i] = row
    assert_eq(form.deliver_batch(rows).length(), 3)
  }
  for n in [0, 33] {
    assert_true(
      try {
        ignore(form.deliver_batch(Array::make(n, row)))
        false
      } catch {
        _ => true
      },
    )
  }
  assert_eq(form.deliver_batch(Array::make(32, row)).length(), 32)
}

///|
test "duplicate JSON names report the logical record across nested arrays and quoted punctuation" {
  let source = "[{\"a\":{\"select\":[\"b,c\",\"d\"]}},{\"a\":\"[],\",\"\\u0061\":\"x\"}]"
  assert_true(
    try {
      ignore(records_from_text(source))
      false
    } catch {
      e => e.to_string().contains("record 2: duplicate field: a")
    },
  )
}

///|
test "delivery enforces required fields even when a draft would flatten" {
  let f = Form::open(required_fixture())
  let missing : Map[String, Value] = {
    "customer": Text("Ada"),
    "approved": Checked(false),
  }
  ignore(Form::open(f.fill(missing)).flatten())
  assert_true(
    try {
      ignore(f.deliver_batch([missing]))
      false
    } catch {
      e =>
        e.to_string().contains("record 1") && e.to_string().contains("approved")
    },
  )
}
