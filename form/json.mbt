///|
/// Named field assignments. {"clear":true} removes a radio or choice selection.
pub fn values_from_json(input : Json) -> Map[String, Value] raise {
  guard input is Object(entries) else { fail("values must be a JSON object") }
  let values : Map[String, Value] = Map([])
  for key, value in entries {
    values[key] = match value {
      String(s) => Text(s)
      True => Checked(true)
      False => Checked(false)
      Object(m) if m.length() == 1 && m.get("clear") is Some(True) =>
        ClearSelection
      Object(m) => {
        guard m.length() == 1 && m.get("select") is Some(selection) else {
          fail(
            key + ": expected {select: string or string array} or {clear: true}",
          )
        }
        match selection {
          String(s) => Selected(s)
          _ => Selections(json_selections(selection, key))
        }
      }
      _ =>
        fail(
          key +
          ": expected string, boolean, {select: string or string array} or {clear: true}",
        )
    }
  }
  values
}

///|
/// Current values in the supported profile; absent values return None.
pub fn Form::value(self : Form, key : String) -> Value? raise {
  let fields = self.controls.filter(c => c.info.name == key)
  guard fields.length() == 1 else { fail("unknown field: " + key) }
  let control = fields[0]
  try {
    match (control.info.kind, inherited(self.document, control.object, "V")) {
      (Text, Some(s)) =>
        Some(Value::Text(read_text_value(s, (control.flags & 4096) != 0)))
      (Checkbox, Some(PdfNameObject(n))) => Some(Checked(n != name("Off")))
      (Radio, Some(PdfNameObject(n))) =>
        if n == name("Off") {
          None
        } else {
          Some(Selected(export_name(n)))
        }
      (Listbox, Some(s)) if (control.flags & 2097152) != 0 => {
        let entries = match s {
          PdfArray(a) => a
          _ => [s]
        }
        Some(Selections(entries.map(s => text(self.document.direct(s)))))
      }
      (Dropdown | Listbox, Some(s)) => Some(Selected(text(s)))
      (_, None) => None
      _ => fail("unsupported current value")
    }
  } catch {
    e => fail("PDF field " + key + " /V: " + e.to_string())
  }
}

///|
/// Parse a flat JSON mapping and reject duplicate names, including escaped aliases.
fn checked_json(source : String) -> Json raise {
  let parsed = @json.parse(source)
  let bytes = @utf8.encode(source)
  let scopes : Array[Map[String, Bool]] = []
  let mut record = 1
  let mut arrays = 0
  let mut i = 0
  while i < bytes.length() {
    if bytes[i] != b'"' {
      if bytes[i] == b'[' {
        arrays += 1
      }
      if bytes[i] == b']' {
        arrays -= 1
      }
      if bytes[i] == b',' && arrays == 1 && scopes.is_empty() {
        record += 1
      }
      if bytes[i] == b'{' {
        scopes.push(Map([]))
      }
      if bytes[i] == b'}' {
        ignore(scopes.pop())
      }
      i += 1
      continue
    }
    let start = i
    i += 1
    while i < bytes.length() && bytes[i] != b'"' {
      if bytes[i] == b'\\' {
        i += 1
      }
      i += 1
    }
    i += 1
    let end = i
    while i < bytes.length() && [b' ', b'\n', b'\r', b'\t'].contains(bytes[i]) {
      i += 1
    }
    if i < bytes.length() && bytes[i] == b':' {
      guard @json.parse(@utf8.decode(bytes[start:end].to_owned()))
        is String(key) else {
        fail("invalid JSON key")
      }
      guard !scopes.is_empty() else { fail("JSON key outside object") }
      let seen = scopes[scopes.length() - 1]
      guard !seen.contains(key) else {
        let prefix = if parsed is Array(_) {
          "record " + record.to_string() + ": "
        } else {
          ""
        }
        fail(prefix + "duplicate field: " + key)
      }
      seen[key] = true
    }
  }
  parsed
}

///|
/// Read a field mapping with duplicate-name rejection in every object scope.
pub fn values_from_text(source : String) -> Map[String, Value] raise {
  values_from_json(checked_json(source))
}

///|
/// Read one to 32 named-value records. No records are silently skipped.
pub fn records_from_text(source : String) -> Array[Map[String, Value]] raise {
  guard checked_json(source) is Array(rows) &&
    rows.length() >= 1 &&
    rows.length() <= 32 else {
    fail("batch needs 1 to 32 JSON records")
  }
  let result = []
  for i, row in rows {
    result.push(
      values_from_json(row) catch {
        e => fail("record \{i+1}: " + e.to_string())
      },
    )
  }
  result
}
