///|
fn inherited(
  doc : @pdf.PdfDocument,
  object : @syntax.PdfObject,
  key : String,
) -> @syntax.PdfObject? raise {
  let mut obj = object
  for _ in 0..<64 {
    if get(doc, obj, key) is Some(v) {
      return Some(v)
    }
    match get(doc, obj, "Parent") {
      Some(p) => obj = p
      None => return None
    }
  }
  fail("Parent chain exceeds limit")
}

///|
fn supported_choice(c : Control) -> Bool {
  (
    c.info.kind == Dropdown &&
    c.flags >= 131072 &&
    (c.flags & 131079) == c.flags
  ) ||
  (c.info.kind == Listbox && c.flags >= 0 && (c.flags & 2097159) == c.flags)
}

///|
fn dropdown_options(
  doc : @pdf.PdfDocument,
  c : Control,
) -> Array[(String, String)] raise {
  guard supported_choice(c) else {
    fail(c.info.name + ": editable or sorted choice flags unsupported")
  }
  guard inherited(doc, c.object, "Opt") is Some(PdfArray(opts)) &&
    !opts.is_empty() &&
    opts.length() <= 4096 else {
    fail(c.info.name + ": missing or oversized Opt array")
  }
  let result = []
  let used : Map[String, Bool] = Map([])
  for i, entry in opts {
    let at = "\{c.info.name}: /Opt[\{i+1}]"
    fn decode_part(s : @syntax.PdfObject, role : String) -> String raise {
      text(doc.direct(s)) catch {
        e => fail("\{at} \{role}: " + e.to_string())
      }
    }
    let pair = match doc.direct(entry) {
      PdfString(_) as s => {
        let value = decode_part(s, "value")
        (value, value)
      }
      PdfArray(a) => {
        guard a.length() == 2 else {
          fail(at + ": option must have export and display strings")
        }
        (decode_part(a[0], "export"), decode_part(a[1], "label"))
      }
      _ => fail(at + ": invalid option")
    }
    guard !pair.0.is_empty() && !used.contains(pair.0) else {
      fail(at + ": empty or repeated option export")
    }
    used[pair.0] = true
    result.push(pair)
  }
  result
}

///|
/// Export values and their display labels in template order. Labels may repeat.
pub fn Form::choice_options(
  self : Form,
  key : String,
) -> Array[(String, String)] raise {
  guard self.controls.filter(c => c.info.name == key) is [c] else {
    fail("unknown field: " + key)
  }
  guard c.info.kind is (Dropdown | Listbox) else {
    fail(key + ": expected dropdown or list box")
  }
  dropdown_options(self.document, c)
}

///|
fn fill_dropdown(
  doc : @pdf.PdfDocument,
  c : Control,
  selected : String,
  face~ : Face?,
) -> Unit raise {
  guard (c.flags & 2097152) == 0 else {
    fail(c.info.name + ": multi-select list requires Selections")
  }
  let options = dropdown_options(doc, c)
  let mut index = -1
  for i, pair in options {
    if pair.0 == selected {
      index = i
    }
  }
  guard index >= 0 else {
    fail(c.info.name + ": unknown dropdown choice " + selected)
  }
  fill_text(
    doc,
    c,
    options[index].1,
    face~,
    stored_value=selected,
    choice=true,
    list_options=if c.info.kind == Listbox { options.map(p => p.1) } else { [] },
    list_indices=[index],
  )
  let field = doc.direct(PdfIndirect(c.number))
  doc.add_object_given_number(
    c.number,
    if c.info.kind == Listbox {
      field
      .add_dict_entry(name("I"), PdfArray([PdfInteger(index)]))
      .add_dict_entry(name("TI"), PdfInteger(0))
    } else {
      field.add_dict_entry(name("I"), PdfArray([PdfInteger(index)]))
    },
  )
}
