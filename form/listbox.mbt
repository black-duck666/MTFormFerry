///|
fn list_drawing(
  labels : Array[String],
  selected : Array[Int32],
  width : Double,
  height : Double,
  size : Double,
  face : Face?,
) -> String raise {
  let leading = size * 1.2
  guard !labels.is_empty() && selected.all(i => i >= 0 && i < labels.length()) else {
    fail("invalid list selection")
  }
  guard labels.length().to_double() * leading <= height - 4.0 else {
    fail("list options would overflow vertically; scrolling is unsupported")
  }
  let out = StringBuilder()
  out.write_string("1 g 0 0 \{width} \{height} re f ")
  for i, label in labels {
    let paint = match face {
      None => {
        guard label.iter().all(ch => ch >= ' ' && ch <= '~') &&
          label.length().to_double() * size * 0.6 <= width - 4 else {
          fail(
            "list row " + (i + 1).to_string() + " exceeds width or needs a font",
          )
        }
        ("FormFerryCourier", "(" + ascii_literal(label) + ")")
      }
      Some(font) => {
        let codes = StringBuilder()
        let mut advance = 0.0
        for ch in label {
          guard font.glyphs.get(ch.to_int()) is Some((_, w)) else {
            fail("missing list glyph " + ch.to_string())
          }
          advance += w.to_double()
          codes.write_string(hex4(font.cid(ch.to_int())))
        }
        guard advance * size <= (width - 4) * 1000 else {
          fail("list row " + (i + 1).to_string() + " exceeds widget width")
        }
        ("FerryCJK", "<" + codes.to_string() + ">")
      }
    }
    let baseline = height - 2.0 - size - i.to_double() * leading
    if selected.contains(i) {
      let bottom = baseline - size * 0.2
      let available = width - 4.0
      out.write_string("0.85 g 2 \{bottom} \{available} \{leading} re f ")
    }
    out.write_string(
      "BT /\{paint.0} \{size} Tf 0 g 1 0 0 1 2 \{baseline} Tm \{paint.1} Tj ET ",
    )
  }
  out.to_string()
}
