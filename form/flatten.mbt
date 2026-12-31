///|
fn box(
  doc : @pdf.PdfDocument,
  obj : @syntax.PdfObject,
  key : String,
) -> (Double, Double, Double, Double) raise {
  guard get(doc, obj, key) is Some(PdfArray(a)) && a.length() == 4 else {
    fail("missing or invalid " + key)
  }
  let x = number(a[0])
  let y = number(a[1])
  let w = number(a[2]) - x
  let h = number(a[3]) - y
  guard w > 0 && h > 0 && w <= 100000 && h <= 100000 else {
    fail("degenerate " + key)
  }
  (x, y, w, h)
}

///|
/// The Form XObject applies its own Matrix when invoked by Do. Compute
/// only its axis-aligned extent here, then map that extent onto Rect.
fn transformed_bounds(
  bounds : (Double, Double, Double, Double),
  matrix : Array[Double],
) -> (Double, Double, Double, Double) raise {
  guard matrix is [a, b, c, d, e, f] && matrix.all(v => v.abs() <= 1.0e9) else {
    fail("invalid appearance Matrix")
  }
  let det = a * d - b * c
  let magnitude = (a.abs() + c.abs()) * (b.abs() + d.abs())
  guard det.abs() > 1.0e-12 * magnitude else {
    fail("degenerate appearance Matrix")
  }
  let (x, y, w, h) = bounds
  let mut left = a * x + c * y + e
  let mut bottom = b * x + d * y + f
  let mut right = left
  let mut top = bottom
  for (u, v) in [(x + w, y), (x, y + h), (x + w, y + h)] {
    let tx = a * u + c * v + e
    let ty = b * u + d * v + f
    left = if tx < left { tx } else { left }
    right = if tx > right { tx } else { right }
    bottom = if ty < bottom { ty } else { bottom }
    top = if ty > top { ty } else { top }
  }
  guard right > left && top > bottom else { fail("collapsed transformed BBox") }
  (left, bottom, right - left, top - bottom)
}

///|
fn check_visible_widget(
  doc : @pdf.PdfDocument,
  widget : @syntax.PdfObject,
) -> Unit raise {
  guard get(doc, widget, "F").unwrap_or(PdfInteger(0)) is PdfInteger(flags) &&
    (flags & 0x13b) == 0 &&
    get(doc, widget, "OC") is None &&
    get(doc, widget, "AA") is None &&
    get(doc, widget, "A") is None else {
    fail("hidden, conditional or active widget")
  }
}

///|
fn paint(
  doc : @pdf.PdfDocument,
  widget : @syntax.PdfObject,
  key : String,
) -> (@syntax.PdfObject, String) raise {
  check_visible_widget(doc, widget)
  guard get(doc, widget, "AP") is Some(ap) &&
    ap.lookup_immediate(name("N")) is Some(n) else {
    fail("missing normal appearance; fill this field first")
  }
  let appearance = match doc.direct(n) {
    PdfDictionary(_) => {
      guard get(doc, widget, "AS") is Some(PdfNameObject(state)) &&
        doc.direct(n).lookup_immediate(state) is Some(r) else {
        fail("missing selected appearance")
      }
      r
    }
    _ => n
  }
  guard appearance is PdfIndirect(_) &&
    doc.direct(appearance) is PdfStreamObject(stream) else {
    fail("expected indirect appearance stream")
  }
  let d = stream.dictionary
  guard get(doc, d, "Subtype") == Some(PdfNameObject(name("Form"))) &&
    get(doc, d, "OC") is None else {
    fail("unsupported appearance type")
  }
  let (x, y, w, h) = box(doc, widget, "Rect")
  let bounds = box(doc, d, "BBox")
  let (u, v, bw, bh) = match get(doc, d, "Matrix") {
    None => bounds
    Some(PdfArray(a)) if a.length() == 6 =>
      transformed_bounds(bounds, a.map(item => number(doc.direct(item))))
    _ => fail("invalid appearance Matrix")
  }
  let sx = w / bw
  let sy = h / bh
  let placement = [sx, sy, x - u * sx, y - v * sy]
  guard placement.all(v => v.abs() <= 1.0e12) && sx > 0 && sy > 0 else {
    fail("out-of-range appearance placement")
  }
  let args = placement.map(a => a.to_string())
  guard args.all(a => !a.contains("e") && !a.contains("E")) else {
    fail("unsupported placement precision")
  }
  (
    appearance,
    "q \{args[0]} 0 0 \{args[1]} \{args[2]} \{args[3]} cm /\{key} Do Q\n",
  )
}

///|
pub fn Form::flatten(self : Form) -> Bytes raise {
  self.render_static(require_print=false)
}

///|
/// Check a filled document for paired print delivery without saving a copy.
/// Call `form.check_print()` after filling. This checks PDF structure and
/// appearance placement, not the pixels produced by a particular printer.
pub fn Form::check_print(self : Form) -> Unit raise {
  let missing = self.missing_required()
  guard missing.is_empty() else {
    fail("missing required fields: " + missing.join(", "))
  }
  ignore(self.render_static(require_print=true))
}

///|
fn Form::render_static(self : Form, require_print~ : Bool) -> Bytes raise {
  let doc = @pdf.pdf_read_document_from_bytes(self.original)
  let catalog = doc.catalog()
  guard get(doc, catalog, "StructTreeRoot") is None &&
    get(doc, catalog, "AcroForm") is Some(acro) &&
    get(doc, acro, "NeedAppearances").unwrap_or(PdfBoolean(false)) ==
    PdfBoolean(false) else {
    fail("tagged forms or stale appearances unsupported")
  }
  let pending : Map[Int32, String] = Map([])
  for c in self.controls {
    if c.info.kind == Text && (c.flags & 4096) != 0 {
      // Existing multiline appearances can have CR or CRLF stored in /V.
      if inherited(doc, c.object, "V") is Some(value) {
        ignore(read_text_value(value, true, existing_breaks=true)) catch {
          e => fail(c.info.name + ": " + e.to_string())
        }
      }
    } else {
      ignore(self.checked_current(c, visible_labels=true))
    }
    guard !c.widgets.is_empty() else { fail(c.info.name + ": no widget") }
    for (id, _) in c.widgets {
      guard !pending.contains(id) else { fail("shared widget") }
      pending[id] = c.info.name
    }
  }
  guard !pending.is_empty() else { fail("nothing to flatten") }
  let pages = doc.page_reference_numbers()
  for id in pages {
    let page = doc.direct(PdfIndirect(id))
    guard page.lookup_immediate(name("Annots")) is Some(raw) else { continue }
    guard doc.direct(raw) is PdfArray(annots) else { fail("invalid Annots") }
    let keep = []
    let ops = StringBuilder()
    let resources = inherited(doc, page, "Resources").unwrap_or(
      PdfDictionary([]),
    )
    let mut objects = get(doc, resources, "XObject").unwrap_or(
      PdfDictionary([]),
    )
    let mut count = 0
    for a in annots {
      let widget = doc.direct(a)
      guard get(doc, widget, "Subtype") is Some(PdfNameObject(kind)) else {
        fail("invalid annotation")
      }
      if kind != name("Widget") {
        keep.push(a)
        continue
      }
      guard a is PdfIndirect(wid) && pending.get(wid) is Some(field) else {
        fail("orphan or repeated widget")
      }
      pending.remove(wid)
      check_placement(doc, widget, id) catch {
        e => fail("\{field}: widget \{wid}: " + e.to_string())
      }
      // An annotation can be visible on screen but omitted by the print renderer.
      if require_print {
        guard get(doc, widget, "F") is Some(PdfInteger(flags)) &&
          (flags & 4) != 0 else {
          fail(
            field +
            ": widget " +
            wid.to_string() +
            " is not printable; enable Print in the template or deliver a static copy only",
          )
        }
      }
      let mut key = "Ferry" + wid.to_string()
      while objects.lookup_immediate(name(key)) is Some(_) {
        key += "X"
      }
      let (appearance, draw) = paint(doc, widget, key) catch {
        e => fail(field + ": " + e.to_string())
      }
      objects = objects.add_dict_entry(name(key), appearance)
      ops.write_string(draw)
      count += 1
    }
    if count == 0 {
      continue
    }
    let contents : Array[@syntax.PdfObject] = [
      PdfIndirect(doc.add_object(raw_stream(b"q\n"))),
    ]
    if page.lookup_immediate(name("Contents")) is Some(old) {
      let refs = match doc.direct(old) {
        PdfArray(a) => a
        _ => [old]
      }
      for r in refs {
        guard r is PdfIndirect(_) && doc.direct(r) is PdfStreamObject(_) else {
          fail("invalid page Contents")
        }
        contents.push(r)
      }
    }
    contents.push(
      PdfIndirect(
        doc.add_object(raw_stream(@utf8.encode("\nQ\n" + ops.to_string()))),
      ),
    )
    let updated = page
      .add_dict_entry(
        name("Resources"),
        resources.add_dict_entry(name("XObject"), objects),
      )
      .add_dict_entry(name("Contents"), PdfArray(contents))
    doc.add_object_given_number(
      id,
      if keep.is_empty() {
        updated.remove_dict_entry(name("Annots"))
      } else {
        updated.add_dict_entry(name("Annots"), PdfArray(keep))
      },
    )
  }
  guard pending.is_empty() else { fail("widget absent from page annotations") }
  doc.add_object_given_number(
    doc.root(),
    catalog.remove_dict_entry(name("AcroForm")),
  )
  let bytes = self.revision(doc)
  let check = @pdf.pdf_read_document_from_bytes(bytes)
  guard get(check, check.catalog(), "AcroForm") is None &&
    check.page_reference_numbers() == pages else {
    fail("flatten verification failed")
  }
  for id in pages {
    if get(check, check.direct(PdfIndirect(id)), "Annots")
      is Some(PdfArray(items)) {
      for a in items {
        guard get(check, check.direct(a), "Subtype") !=
          Some(PdfNameObject(name("Widget"))) else {
          fail("remaining widget")
        }
      }
    }
  }
  bytes
}
