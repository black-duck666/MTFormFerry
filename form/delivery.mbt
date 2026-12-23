///|
/// Bound the encoded revision, including the source prefix and embedded resources.
fn check_output_size(size : Int32) -> Unit raise {
  guard size <= 33554432 else {
    fail(
      "PDF output is \{size} bytes, exceeds 32 MiB; use a smaller template or font",
    )
  }
}

///|
fn add_to_batch(total : Int64, size : Int32, record : Int32) -> Int64 raise {
  let next = total + size.to_int64()
  guard next <= 67108864L else {
    fail(
      "record \{record}: batch output is \{next} bytes, exceeds 64 MiB; split the batch",
    )
  }
  next
}

///|
/// Use the same serialization boundary for static and editable copies.
fn Form::revision(self : Form, doc : @pdf.PdfDocument) -> Bytes raise {
  let bytes = @pdf.pdf_write_document_incremental_update(self.original, doc)
  check_output_size(bytes.length())
  guard bytes.length() >= self.original.length() &&
    bytes[:self.original.length()] == self.original[:] else {
    fail("incremental output changed the source prefix")
  }
  bytes
}

///|
/// Compare untouched PDF objects without decoding unsupported controls.
fn unchanged(a : @syntax.PdfObject, b : @syntax.PdfObject) -> Bool raise {
  a == b || @pdf.pdf_write_object(a) == @pdf.pdf_write_object(b)
}

///|
fn Form::verify_fields(
  self : Form,
  output : Form,
  writes : Map[String, Value?],
  locked : Map[String, Bool],
  complete : Bool,
) -> Unit raise {
  guard output.controls.length() == self.controls.length() else {
    fail("output changed field count")
  }
  for i, before in self.controls {
    let key = before.info.name
    let after = output.controls[i]
    let locking = locked.contains(key)
    let flags = if locking { before.flags | 1 } else { before.flags }
    guard after.info.name == key &&
      before.number == after.number &&
      before.info.kind == after.info.kind &&
      after.flags == flags &&
      before.widgets.length() == after.widgets.length() else {
      fail(key + ": field identity, flags or widget count changed")
    }
    let expected = writes.get(key)
    if expected is Some(target) {
      let actual = output.checked_current(after)
      let ok = match target {
        Some(v) => matches_value(v, actual)
        None => actual is None
      }
      guard ok else { fail(key + ": output value mismatch") }
    } else {
      let same = if locking {
        unchanged(
          before.object.remove_dict_entry(name("Ff")),
          after.object.remove_dict_entry(name("Ff")),
        )
      } else {
        unchanged(before.object, after.object)
      }
      guard same &&
        inherited(self.document, before.object, "V") ==
        inherited(output.document, after.object, "V") else {
        fail(key + ": retained field changed")
      }
    }
    for j, pair in before.widgets {
      let (id, w) = after.widgets[j]
      guard pair.0 == id else { fail(key + ": widget identity changed") }
      if expected is None {
        if id != before.number && !unchanged(pair.1, w) {
          fail(key + ": retained widget changed")
        }
      } else if before.info.kind is (Text | Dropdown | Listbox) {
        guard get(output.document, w, "AP") is Some(ap) &&
          get(output.document, ap, "N")
          is Some(PdfStreamObject(stream) as normal) &&
          get(output.document, stream.dictionary, "Subtype") ==
          Some(PdfNameObject(name("Form"))) &&
          normal.stream_bytes().length() > 0 else {
          fail(key + ": missing output appearance")
        }
      }
    }
  }
  if complete {
    let missing = output.missing_required()
    guard missing.is_empty() else {
      fail("missing required fields: " + missing.join(", "))
    }
  }
}

///|
fn Form::deliver(
  self : Form,
  doc : @pdf.PdfDocument,
  writes : Map[String, Value?],
  complete : Bool,
  locked~ : Map[String, Bool] = Map([]),
) -> Bytes raise {
  let bytes = self.revision(doc)
  self.verify_fields(Form::open(bytes), writes, locked, complete)
  bytes
}
