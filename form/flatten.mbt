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
fn paint(
  doc : @pdf.PdfDocument,
  widget : @syntax.PdfObject,
  key : String,
) -> (@syntax.PdfObject, String) raise {
  guard get(doc, widget, "F").unwrap_or(PdfInteger(0)) is PdfInteger(flags) &&
    (flags & 0x13b) == 0 &&
    get(doc, widget, "OC") is None &&
    get(doc, widget, "AA") is None &&
    get(doc, widget, "A") is None else {
    fail("hidden, conditional or active widget")
  }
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
  if get(doc, d, "Matrix") is Some(m) {
    guard m is PdfArray(a) && a.length() == 6 else { fail("invalid Matrix") }
    for i, v in a {
      guard number(v) == (if i == 0 || i == 3 { 1.0 } else { 0.0 }) else {
        fail("nonidentity appearance Matrix")
      }
    }
  }
  let (x, y, w, h) = box(doc, widget, "Rect")
  let (u, v, bw, bh) = box(doc, d, "BBox")
  let sx = w / bw
  let sy = h / bh
  let args = [sx, sy, x - u * sx, y - v * sy].map(a => a.to_string())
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
    ignore(self.checked_current(c))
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
  let bytes = @pdf.pdf_write_document_incremental_update(self.original, doc)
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
