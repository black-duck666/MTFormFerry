///|
fn number(obj : @syntax.PdfObject) -> Double raise {
  match obj {
    PdfInteger(i) => i.to_double()
    PdfReal(d) => d
    _ => fail("rectangle must contain numbers")
  }
}

///|
fn ascii_literal(s : String) -> String {
  let out = StringBuilder()
  for c in s {
    if c == '(' || c == ')' || c == '\\' {
      out.write_char('\\')
    }
    out.write_char(c)
  }
  out.to_string()
}

///|
// ISO 32000-1 Table 228. Comb always uses fixed cells, so the viewer's
// DoNotSpellCheck and DoNotScroll bits do not change appearance generation.
fn supported_text_flags(flags : Int32) -> Bool {
  let allowed = if (flags & 0x1000000) != 0 {
    0x1000000 | 0x400000 | 0x800000 | 7
  } else {
    4096 | 7
  }
  (flags & allowed) == flags
}

///|
fn text_limit(doc : @pdf.PdfDocument, c : Control) -> Int32? raise {
  let limit = match inherited(doc, c.object, "MaxLen") {
    None => None
    Some(PdfInteger(n)) if n >= 0 => Some(n)
    _ => fail(c.info.name + ": invalid MaxLen")
  }
  if (c.flags & 16777216) != 0 {
    guard limit is Some(n) && n > 0 && n <= 4096 else {
      fail(c.info.name + ": Comb requires MaxLen in 1..4096")
    }
  }
  limit
}

///|
fn check_text(
  doc : @pdf.PdfDocument,
  c : Control,
  value : String,
) -> Int32 raise {
  guard supported_text_flags(c.flags) else {
    fail(c.info.name + ": unsupported field flags /Ff \{c.flags}")
  }
  let limit = text_limit(doc, c)
  guard value.length() <= 4096 else {
    fail(c.info.name + ": text exceeds 4096 UTF-16 code units")
  }
  if limit is Some(n) && value.length() > n {
    fail(c.info.name + ": MaxLen exceeded (\{value.length()} > \{n})")
  }
  if (c.flags & 16777216) != 0 && limit is Some(cells) {
    guard value.iter().all(ch => ch.to_int() >= 32 && ch.to_int() <= 126) else {
      fail(c.info.name + ": Comb requires printable ASCII")
    }
    return cells
  }
  0
}

///|
fn fill_text(
  doc : @pdf.PdfDocument,
  control : Control,
  value : String,
  face~ : Face? = None,
  stored_value? : String,
  choice~ : Bool = false,
  list_options~ : Array[String] = [],
  list_indices~ : Array[Int32] = [],
  fit_text~ : Bool = false,
) -> Unit raise {
  let multiline = !choice && (control.flags & 4096) != 0
  let comb = !choice && (control.flags & 16777216) != 0
  let alignment = if choice { 0 } else { text_alignment(doc, control) }
  let cells = if choice {
    guard supported_choice(control) else {
      fail(control.info.name + ": unsupported field flags /Ff \{control.flags}")
    }
    0
  } else {
    check_text(doc, control, value)
  }
  // A list draws every row, even when the requested selection is empty.
  let list = control.info.kind == Listbox
  let labels = if list { list_options } else { [value] }
  let unicode = labels.any(s => s.iter().any(c => c.to_int() >= 128))
  guard value.length() <= 4096 &&
    value
    .iter()
    .all(c => {
      (c.to_int() >= 32 && (c.to_int() <= 126 || (face is Some(_) && !comb))) ||
      (multiline && c == '\n')
    }) else {
    fail(
      control.info.name +
      ": use printable ASCII or supply a TTF for plain text, max 4096",
    )
  }
  let stored = text_bytes(stored_value.unwrap_or(value))
  let font = @syntax.PdfDictionary([
    (name("Type"), PdfNameObject(name("Font"))),
    (name("Subtype"), PdfNameObject(name("Type1"))),
    (name("BaseFont"), PdfNameObject(name("Courier"))),
  ])
  let font_number = if unicode {
    guard face is Some(f) else {
      fail(control.info.name + ": supply a TrueType font for Chinese labels")
    }
    f.embed_labels(doc, labels) catch {
      e => fail(control.info.name + ": " + e.to_string())
    }
  } else {
    doc.add_object(font)
  }
  let resources = @syntax.PdfDictionary([
    (
      name("Font"),
      PdfDictionary([
        (
          name(if unicode { "FerryCJK" } else { "FormFerryCourier" }),
          PdfIndirect(font_number),
        ),
      ]),
    ),
  ])
  // Each widget has its own measured size and appearance stream.
  for (id, widget) in control.widgets {
    guard get(doc, widget, "Subtype") == Some(PdfNameObject(name("Widget"))) else {
      fail(control.info.name + ": text needs Widget annotations")
    }
    if get(doc, widget, "MK") is Some(mk) {
      guard get(doc, mk, "R") is None ||
        get(doc, mk, "R") == Some(PdfInteger(0)) else {
        fail(control.info.name + ": rotated widget unsupported")
      }
    }
    guard get(doc, widget, "Rect") is Some(PdfArray(rect)) && rect.length() == 4 else {
      fail(control.info.name + ": invalid widget Rect")
    }
    let width = number(rect[2]) - number(rect[0])
    let height = number(rect[3]) - number(rect[1])
    guard width >= 8.0 &&
      height >= 10.0 &&
      width <= 10000.0 &&
      height <= 10000.0 else {
      fail(control.info.name + ": invalid widget dimensions")
    }
    let size = if height - 4.0 < 12.0 { height - 4.0 } else { 12.0 }
    let drawing = if list {
      let drawing = list_drawing(
        list_options,
        list_indices,
        width,
        height,
        size,
        if unicode {
          face
        } else {
          None
        },
      ) catch {
        e => fail(control.info.name + ": " + e.to_string())
      }
      drawing
    } else if unicode {
      guard face is Some(f) else {
        fail(control.info.name + ": supply a TrueType font for Chinese labels")
      }
      f.layout(
        value,
        width,
        height,
        size,
        multiline,
        alignment,
        fit_text && !choice,
      ) catch {
        e => fail(control.info.name + ": " + e.to_string())
      }
    } else {
      let (size, operators) = try {
        if comb {
          comb_layout(value, cells, width, size, alignment, fit_text)
        } else {
          fitted_layout(
            value,
            width,
            height,
            size,
            multiline,
            alignment,
            fit_text && !choice,
          )
        }
      } catch {
        e => fail(control.info.name + ": " + e.to_string())
      }
      "BT /FormFerryCourier \{size} Tf 0 g \{operators} ET"
    }
    let content = @utf8.encode("q 0 0 \{width} \{height} re W n \{drawing} Q\n")
    let stream = @syntax.pdf_stream(
      PdfDictionary([
        (name("Type"), PdfNameObject(name("XObject"))),
        (name("Subtype"), PdfNameObject(name("Form"))),
        (
          name("BBox"),
          PdfArray([
            PdfInteger(0),
            PdfInteger(0),
            PdfReal(width),
            PdfReal(height),
          ]),
        ),
        (name("Resources"), resources),
        (name("Length"), PdfInteger(content.length())),
      ]),
      StreamGot(content),
    )
    let ap = match get(doc, widget, "AP") {
      Some(a) => a
      None => PdfDictionary([])
    }
    guard get(doc, ap, "R") is None && get(doc, ap, "D") is None else {
      fail(control.info.name + ": rollover/down appearances unsupported")
    }
    let appearance = doc.add_object(stream)
    let updated = widget.add_dict_entry(
      name("AP"),
      ap.add_dict_entry(name("N"), PdfIndirect(appearance)),
    )
    let updated = if id == control.number {
      updated.add_dict_entry(name("V"), PdfString(stored))
    } else {
      updated
    }
    doc.add_object_given_number(id, updated)
  }
  if !control.widgets.any(pair => pair.0 == control.number) {
    doc.add_object_given_number(
      control.number,
      control.object.add_dict_entry(name("V"), PdfString(stored)),
    )
  }
}

///|
fn text_alignment(doc : @pdf.PdfDocument, c : Control) -> Int32 raise {
  let q = match inherited(doc, c.object, "Q") {
    Some(v) => Some(v)
    None =>
      match get(doc, doc.catalog(), "AcroForm") {
        Some(acro) => get(doc, acro, "Q")
        None => None
      }
  }
  match q {
    None => 0
    Some(PdfInteger(n)) if n >= 0 && n <= 2 => n
    _ => fail(c.info.name + ": Q must be 0 (left), 1 (center) or 2 (right)")
  }
}
