///|
/// A page and its widgets share default user space, even on rotated pages.
/// Intersect with both inherited boxes. A shared edge has no printable area.
fn check_placement(
  doc : @pdf.PdfDocument,
  widget : @syntax.PdfObject,
  page_id : Int32,
) -> Unit raise {
  if widget.lookup_immediate(name("P")) is Some(owner) &&
    owner != PdfIndirect(page_id) {
    fail("widget /P must reference page object \{page_id} from /Annots")
  }
  let page = doc.direct(PdfIndirect(page_id))
  let (x, y, w, h) = box(doc, widget, "Rect")
  let mut left = x
  let mut bottom = y
  let mut right = x + w
  let mut top = y + h
  for key in ["MediaBox", "CropBox"] {
    guard inherited(doc, page, key) is Some(raw) else {
      if key == "CropBox" {
        continue
      }
      fail("page object \{page_id}: missing /MediaBox")
    }
    guard raw is PdfArray(a) && a.length() == 4 else {
      fail("page object \{page_id}: invalid /\{key}")
    }
    let coords = a.map(v => number(doc.direct(v))) catch {
      e => fail("page object \{page_id}: invalid /\{key}: " + e.to_string())
    }
    let x0 = coords[0]
    let y0 = coords[1]
    let x1 = coords[2]
    let y1 = coords[3]
    guard x0 != x1 && y0 != y1 else {
      fail("page object \{page_id}: degenerate /\{key}")
    }
    left = left.max(x0.min(x1))
    bottom = bottom.max(y0.min(y1))
    right = right.min(x0.max(x1))
    top = top.min(y0.max(y1))
    guard left < right && bottom < top else {
      fail(
        "page object \{page_id}: widget outside visible /\{key}, move it inside the page",
      )
    }
  }
}

///|
/// Only selected options need visible labels. Keep blank placeholders and
/// export values intact for drafts and interchange.
fn check_selected_labels(
  doc : @pdf.PdfDocument,
  c : Control,
  value : Value?,
) -> Unit raise {
  guard c.info.kind is (Dropdown | Listbox) else { return }
  let selected = match value {
    Some(Selected(s)) => [s]
    Some(Selections(ss)) => ss
    _ => return
  }
  let options = dropdown_options(doc, c)
  ignore(selection_indices(c, options, selected, visible_labels=true))
}
