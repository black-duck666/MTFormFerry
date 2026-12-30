///|
fn text_operators(
  value : String,
  width : Double,
  height : Double,
  size : Double,
  multiline : Bool,
  alignment~ : Int32 = 0,
) -> String raise {
  guard alignment >= 0 && alignment <= 2 else { fail("invalid text alignment") }
  if !multiline {
    guard value.length().to_double() * size * 0.6 <= width - 4.0 else {
      fail("text would overflow at the plain 12pt style")
    }
    let x = aligned_x(value.length(), width, size, alignment)
    return "\{x} 3 Td (\{ascii_literal(value)}) Tj"
  }
  let columns = ((width - 4.0) / (size * 0.6)).to_int()
  guard columns > 0 else { fail("text box too narrow") }
  let lines = []
  let mut line = ""
  for c in value {
    if c == '\n' {
      lines.push(line)
      line = ""
    } else {
      if line.length() == columns {
        lines.push(line)
        line = ""
      }
      line += c.to_string()
    }
  }
  lines.push(line)
  let leading = size * 1.2
  guard lines.length().to_double() * leading <= height - 4.0 else {
    fail("multiline text would overflow vertically")
  }
  let out = StringBuilder()
  for i, s in lines {
    let baseline = height - 2.0 - size - i.to_double() * leading
    let x = aligned_x(s.length(), width, size, alignment)
    out.write_string("1 0 0 1 \{x} \{baseline} Tm (\{ascii_literal(s)}) Tj ")
  }
  out.to_string()
}

///|
fn aligned_x(
  length : Int32,
  width : Double,
  size : Double,
  alignment : Int32,
) -> Double {
  let occupied = length.to_double() * size * 0.6
  match alignment {
    1 => (width - occupied) / 2.0
    2 => width - 2.0 - occupied
    _ => 2.0
  }
}

///|
fn read_text_value(
  obj : @syntax.PdfObject,
  multiline : Bool,
  existing_breaks~ : Bool = false,
) -> String raise {
  guard obj is PdfString(bytes) else { fail("text value must be a string") }
  if bytes.length() >= 2 && bytes[0] == 0xfe && bytes[1] == 0xff {
    guard bytes.length() % 2 == 0 else {
      fail("invalid UTF-16BE: odd byte count after BOM, check for truncation")
    }
    let points = @pdf.pdf_codepoints_of_utf16be(bytes[2:]) catch {
      _ =>
        fail(
          "invalid UTF-16BE: unpaired surrogate, supply a complete high/low pair",
        )
    }
    guard points.all(n => {
      (n >= 32 && (n < 127 || n >= 160)) ||
      (multiline && (n == 10 || (existing_breaks && n == 13)))
    }) else {
      fail("invalid control in UTF-16 text")
    }
    return @utf8.decode(@pdf.pdf_utf8_of_codepoints(points))
  }
  guard bytes
    .iter()
    .all(c => {
      (c.to_int() >= 32 && c.to_int() <= 126) ||
      (multiline && (c == b'\n' || (existing_breaks && c == b'\r')))
    }) else {
    fail("unsupported text encoding")
  }
  @utf8.decode(bytes)
}

///|
fn text_bytes(s : String) -> Bytes raise {
  if s.iter().all(c => c.to_int() < 128) {
    return @utf8.encode(s)
  }
  @pdf.pdf_utf16be_of_codepoints(s.iter().map(c => c.to_int()).to_array())
}
