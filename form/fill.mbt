///|
fn checkbox(
  doc : @pdf.PdfDocument,
  control : Control,
  checked : Bool,
) -> Unit raise {
  let mut selected = name("Off")
  let states = []
  for (number, widget) in control.widgets {
    guard get(doc, widget, "AP") is Some(ap) &&
      get(doc, ap, "N") is Some(PdfDictionary(entries)) else {
      fail(control.info.name + ": checkbox needs existing normal appearances")
    }
    let on = entries.filter(pair => pair.0 != name("Off"))
    guard on.length() == 1 && entries.any(pair => pair.0 == name("Off")) else {
      fail(control.info.name + ": ambiguous checkbox appearance states")
    }
    for (_, appearance) in entries {
      guard doc.direct(appearance) is PdfStreamObject(_) else {
        fail(control.info.name + ": appearance state must be a stream")
      }
    }
    let state = if checked { on[0].0 } else { name("Off") }
    guard states.is_empty() || selected == state else {
      fail(control.info.name + ": inconsistent widget export values")
    }
    selected = state
    states.push(
      (number, widget.add_dict_entry(name("AS"), PdfNameObject(state))),
    )
  }
  let field = control.object.add_dict_entry(name("V"), PdfNameObject(selected))
  doc.add_object_given_number(control.number, field)
  for (number, widget) in states {
    let updated = if number == control.number {
      widget.add_dict_entry(name("V"), PdfNameObject(selected))
    } else {
      widget
    }
    doc.add_object_given_number(number, updated)
  }
}

///|
/// Return a new PDF. Errors never mutate this Form or its input bytes.
pub fn Form::fill(
  self : Form,
  values : Map[String, Value],
  complete~ : Bool = false,
  fit_text~ : Bool = false,
) -> Bytes raise {
  let doc = @pdf.pdf_read_document_from_bytes(self.original)
  let face = match self.font {
    Some(b) => Some(load_face(b))
    None => None
  }
  for key, _ in values {
    guard self.controls.any(c => c.info.name == key) else {
      fail("unknown field: " + key)
    }
  }
  let expected = Map([])
  for control in self.controls {
    let key = control.info.name
    guard values.get(key) is Some(value) else { continue }
    write_value(doc, control, value, fit_text, face~)
    expected[key] = Some(value)
  }
  if face is Some(f) {
    f.finish(doc, self.original)
  }
  self.deliver(doc, expected, complete)
}

///|
fn write_value(
  doc : @pdf.PdfDocument,
  control : Control,
  value : Value,
  fit_text : Bool,
  face~ : Face?,
) -> Unit raise {
  let key = control.info.name
  guard !control.info.read_only else { fail(key + ": field is read-only") }
  match (control.info.kind, value) {
    (Checkbox, Checked(b)) => checkbox(doc, control, b)
    (Radio | Dropdown | Listbox, ClearSelection) =>
      clear_control(doc, control, face~)
    (Text, Text(s)) => fill_text(doc, control, s, fit_text~, face~)
    (Radio, Selected(s)) => fill_radio(doc, control, s)
    (Dropdown | Listbox, Selected(s)) => fill_dropdown(doc, control, s, face~)
    (Listbox, Selections(s)) => fill_multi(doc, control, s, face~)
    _ => fail(key + ": unsupported field/value combination")
  }
}
