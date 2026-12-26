///|
/// Reject restricted and bitmap-only fonts even if the caller supplies them.
fn allow_subset(rights : Int32) -> Bool raise {
  guard (rights & 0xfeff) == 0 || (rights & 0xfeff) == 8 else {
    fail("font does not permit editable embedding")
  }
  (rights & 0x100) == 0
}

///|
/// Generate an unused six-letter tag across earlier incremental revisions.
fn subset_name(source : Bytes, resource : Int32) -> String raise {
  let mut serial = resource
  for _ in 0..<4096 {
    let prefix = StringBuilder()
    let mut n = serial
    for _ in 0..<6 {
      prefix.write_char((65 + n % 26).unsafe_to_char())
      n = n / 26
    }
    let tag = prefix.to_string() + "+"
    if source.find(@utf8.encode(tag)) is None {
      return tag + "FerryTrueType"
    }
    serial += 1
  }
  fail("no free subset font tag")
}

///|
fn Face::program(
  self : Face,
  gids : Array[Int32],
) -> (Bytes, @subsetter.GlyphRemapper?) raise {
  if !self.subset {
    return (self.data, None)
  }
  let mapping = @subsetter.GlyphRemapper::new_from_glyphs_sorted(gids)
  let program = @subsetter.subset(self.data, 0, mapping) catch {
    e => fail("cannot subset TrueType font: " + Show::to_string(e))
  }
  let metrics = @pdf.pdf_truetype_metrics(program)
  guard metrics.num_glyphs >= mapping.num_gids() &&
    !metrics.advance_widths.is_empty() &&
    metrics.units_per_em > 0 else {
    fail("invalid subset metrics")
  }
  for n, _ in self.cids {
    let (original, advance) = self.glyphs[n]
    guard mapping.get(original) is Some(id) && id > 0 && id < metrics.num_glyphs else {
      fail("missing subset glyph")
    }
    let width = metrics.advance_widths
      .get(id)
      .unwrap_or(metrics.advance_widths[metrics.advance_widths.length() - 1])
    guard (width * 1000 + metrics.units_per_em / 2) / metrics.units_per_em ==
      advance else {
      fail("subset changed glyph width")
    }
  }
  (program, Some(mapping))
}
