///|
/// Index page membership once. Multiple occurrences are ambiguous even on one page.
fn Form::annotation_pages(self : Form) -> Map[Int32, (Int32, Int32)] raise {
  let pages = Map([])
  if !self.controls.any(c => (c.flags & 2) != 0) {
    return pages
  }
  let doc = self.document
  for page_id in doc.page_reference_numbers() {
    let page = doc.direct(PdfIndirect(page_id))
    if get(doc, page, "Annots") is Some(raw) {
      guard raw is PdfArray(items) else {
        fail("page \{page_id}: invalid /Annots")
      }
      for item in items {
        if item is PdfIndirect(id) {
          let (count, _) = pages.get(id).unwrap_or((0, page_id))
          pages[id] = (count + 1, page_id)
        }
      }
    }
  }
  pages
}

///|
fn Form::required_present(
  self : Form,
  c : Control,
  candidate : Value?,
  pages : Map[Int32, (Int32, Int32)],
) -> Bool raise {
  let key = c.info.name
  for (id, widget) in c.widgets {
    let (count, page_id) = pages.get(id).unwrap_or((0, 0))
    guard count == 1 else {
      fail(
        "\{key}: widget \{id} occurs \{count} times in page annotations, expected once",
      )
    }
    try {
      guard get(self.document, widget, "Subtype") ==
        Some(PdfNameObject(name("Widget"))) else {
        fail("expected /Subtype /Widget")
      }
      check_visible_widget(self.document, widget)
      check_placement(self.document, widget, page_id)
    } catch {
      e => fail("\{key}: widget \{id}: " + e.to_string())
    }
  }
  // Writers have already checked supplied candidates. Inspect retained values
  // without redrawing them or requiring a font for a locked Unicode field.
  if candidate is Some(_) {
    check_selected_labels(self.document, c, candidate)
    return value_present(candidate)
  }
  let current = self.checked_current(c, visible_labels=true)
  if c.info.kind == Text {
    let s = match current {
      Some(Text(s)) => s
      _ => ""
    }
    ignore(check_text(self.document, c, s))
  }
  value_present(current)
}

///|
/// Return missing Required fields in source order. Unsupported or invisible required controls raise.
/// FormFerry's completion policy treats Off, empty and Unicode whitespace-only text as missing.
pub fn Form::missing_required(self : Form) -> Array[String] raise {
  let missing = []
  let pages = self.annotation_pages()
  for c in self.controls {
    if (c.flags & 2) == 0 {
      continue
    }
    let present = self.required_present(c, None, pages)
    if !present {
      missing.push(c.info.name)
    }
  }
  missing
}

///|
fn value_present(value : Value?) -> Bool {
  match value {
    Some(Text(s)) => s.iter().any(ch => !ch.is_whitespace())
    Some(Checked(b)) => b
    Some(Selected(s)) => !s.is_empty()
    Some(Selections(s)) => !s.is_empty()
    Some(ClearSelection) | None => false
  }
}
