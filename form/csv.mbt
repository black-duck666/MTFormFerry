///|
fn csv_push_cell(
  rows : Array[Array[String]],
  row : Array[String],
  value : String,
) -> Unit raise {
  let col = row.length() + 1
  if col > 4096 || value.length() > 4096 {
    let at = if rows.is_empty() {
      "CSV header, column \{col}"
    } else {
      let field = match rows[0].get(col - 1) {
        Some(key) if !key.is_empty() =>
          " (" + Json::string(key).stringify() + ")"
        _ => ""
      }
      "CSV record \{rows.length()}, column \{col}\{field}"
    }
    if col > 4096 {
      fail(at + ": exceeds 4096 columns")
    }
    fail(at + ": cell has \{value.length()} UTF-16 code units; maximum 4096")
  }
  row.push(value)
}

///|
// Bounded CSV input profile for the form workflow, not a general CSV API.
fn csv_rows(source : String) -> Array[Array[String]] raise {
  let bytes = source.iter().map(c => c.to_int()).to_array()
  guard bytes.length() > 0 && @utf8.encode(source).length() <= 1048576 else {
    fail("CSV needs 1 byte to 1 MiB")
  }
  guard bytes
    .iter()
    .all(b => {
      (b >= 32 && b <= 126) || (b >= 160 && b != 0xfeff) || b == 13 || b == 10
    }) else {
    fail("CSV contains a BOM or unsupported control character")
  }
  let rows = []
  let mut row : Array[String] = []
  let mut cell = StringBuilder()
  // 0: start; 1: unquoted; 2: quoted; 3: closed quote.
  let mut state = 0
  let mut i = 0
  while i < bytes.length() {
    let b = bytes[i]
    if state == 2 {
      if b == 34 {
        if i + 1 < bytes.length() && bytes[i + 1] == 34 {
          cell.write_char('"')
          i += 2
        } else {
          state = 3
          i += 1
        }
      } else {
        cell.write_char(b.unsafe_to_char())
        i += 1
      }
    } else if b == 44 || b == 13 || b == 10 {
      csv_push_cell(rows, row, cell.to_string())
      cell = StringBuilder()
      state = 0
      i += 1
      if b != 44 {
        if b == 13 {
          guard i < bytes.length() && bytes[i] == 10 else {
            fail("CSV bare CR record separator")
          }
          i += 1
        }
        rows.push(row)
        guard rows.length() <= 33 else { fail("CSV exceeds 32 data records") }
        row = []
      }
    } else if b == 34 {
      guard state == 0 else { fail("CSV quote inside an unquoted cell") }
      state = 2
      i += 1
    } else {
      guard state != 3 else { fail("CSV characters after a closing quote") }
      cell.write_char(b.unsafe_to_char())
      state = 1
      i += 1
    }
  }
  guard state != 2 else { fail("CSV unterminated quoted cell") }
  if state != 0 || !row.is_empty() || bytes[bytes.length() - 1] == 44 {
    csv_push_cell(rows, row, cell.to_string())
    rows.push(row)
  }
  guard rows.length() >= 2 && rows.length() <= 33 else {
    fail("CSV needs a header and 1 to 32 data records")
  }
  rows
}

///|
/// Convert a headered CSV into typed form records without trimming or inference.
/// Text cells are literal; checkboxes require true/false; choices use actual exports.
pub fn Form::records_from_csv(
  self : Form,
  source : String,
) -> Array[Map[String, Value]] raise {
  let rows = csv_rows(source)
  let headers = rows[0]
  let seen : Map[String, Bool] = Map([])
  let controls = []
  for key in headers {
    guard !key.is_empty() && !seen.contains(key) else {
      fail("CSV empty or duplicate header: " + key)
    }
    seen[key] = true
    let matches = self.controls.filter(c => c.info.name == key)
    guard matches.length() == 1 else { fail("CSV unknown field: " + key) }
    let c = matches[0]
    guard !c.info.read_only && c.info.kind != Unsupported else {
      fail("CSV field cannot be written: " + key)
    }
    controls.push(c)
  }
  let result = []
  for index in 1..<rows.length() {
    let cells = rows[index]
    guard cells.length() == headers.length() else {
      fail("CSV record \{index}: column count differs from header")
    }
    let record : Map[String, Value] = Map([])
    for col, c in controls {
      let s = cells[col]
      record[c.info.name] = match c.info.kind {
        Text => {
          guard self.font is Some(_) || s.iter().all(c => c.to_int() < 128) else {
            fail(
              "CSV record \{index}, \{c.info.name}: non-ASCII text requires a font",
            )
          }
          Value::Text(s)
        }
        Checkbox => {
          guard s == "true" || s == "false" else {
            fail(
              "CSV record \{index}, \{c.info.name}: checkbox needs true or false",
            )
          }
          Checked(s == "true")
        }
        Radio | Dropdown | Listbox =>
          if c.info.kind == Listbox && (c.flags & 2097152) != 0 {
            let selected = try {
              let items = json_selections(@json.parse(s), c.info.name)
              ignore(
                selection_indices(c, dropdown_options(self.document, c), items),
              )
              items
            } catch {
              e => fail("CSV record \{index}, \{c.info.name}: " + e.to_string())
            }
            Selections(selected)
          } else {
            guard self.choices(c.info.name).contains(s) else {
              fail("CSV record \{index}, \{c.info.name}: unknown choice export")
            }
            Selected(s)
          }
        Unsupported => fail("CSV unsupported field: " + c.info.name)
      }
    }
    result.push(record)
  }
  result
}
