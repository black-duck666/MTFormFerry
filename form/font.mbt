///|
priv struct Face {
  data : Bytes
  glyphs : Map[Int32, (Int32, Int32)]
  bbox : Array[Int32]
  ascent : Int32
  descent : Int32
  subset : Bool
  cids : Map[Int32, Int32]
  mut resource : Int32?
}

///|
fn load_face(data : Bytes) -> Face raise {
  guard data.length() >= 12 &&
    data.length() <= 16777216 &&
    data[:4].to_owned() == b"\x00\x01\x00\x00" else {
    fail("expected a static TrueType font up to 16 MiB")
  }
  guard @pdf.pdf_truetype_table(data, "glyf") is Some(_) &&
    @pdf.pdf_truetype_table(data, "loca") is Some(_) &&
    @pdf.pdf_truetype_table(data, "fvar") is None &&
    @pdf.pdf_truetype_table(data, "OS/2") is Some(os) &&
    os.length >= 72 &&
    os.offset >= 0 &&
    os.offset <= data.length() - 72 else {
    fail("incomplete or variable TrueType font")
  }
  let rights = data[os.offset + 8].to_int() * 256 + data[os.offset + 9].to_int()
  let subset = allow_subset(rights)
  let m = @pdf.pdf_truetype_metrics(data)
  let desc = @pdf.pdf_truetype_descriptor_metrics(data)
  guard m.units_per_em >= 16 &&
    m.units_per_em <= 16384 &&
    !m.advance_widths.is_empty() &&
    m.advance_widths.length() <= m.num_glyphs else {
    fail("invalid TrueType metrics")
  }
  let glyphs = Map([])
  for g in @pdf.pdf_truetype_cmap_glyphs(data) {
    let id = g.glyph_index
    if id > 0 && id < m.num_glyphs {
      let w = m.advance_widths
        .get(id)
        .unwrap_or(m.advance_widths[m.advance_widths.length() - 1])
      glyphs[g.codepoint] = (
        id,
        (w * 1000 + m.units_per_em / 2) / m.units_per_em,
      )
    }
  }
  guard !glyphs.is_empty() else { fail("no usable Unicode cmap") }
  {
    data,
    glyphs,
    bbox: [m.minx, m.miny, m.maxx, m.maxy],
    ascent: desc.ascent,
    descent: desc.descent,
    subset,
    cids: Map([]),
    resource: None,
  }
}

///|
fn hex4(n : Int32) -> String {
  let s = n.to_string(radix=16)
  "0".repeat(4 - s.length()) + s
}

///|
fn raw_stream(data : Bytes, font~ : Bool = false) -> @syntax.PdfObject {
  let dict : Array[(@core.PdfName, @syntax.PdfObject)] = [
    (name("Length"), PdfInteger(data.length())),
  ]
  if font {
    dict.push((name("Length1"), PdfInteger(data.length())))
  }
  @syntax.pdf_stream(PdfDictionary(dict), StreamGot(data))
}

///|
fn Face::embed_labels(
  self : Face,
  doc : @pdf.PdfDocument,
  labels : Array[String],
) -> Int32 raise {
  for s in labels {
    for c in s {
      if c == '\n' {
        continue
      }
      let n = c.to_int()
      guard (n >= 32 && n <= 126) ||
        (n >= 0x3000 && n <= 0x303f) ||
        (n >= 0x3400 && n <= 0x9fff) ||
        (n >= 0xff01 && n <= 0xff60) ||
        (
          n >= 0x2000 &&
          n <= 0x206f &&
          (n == 0x2014 || n == 0x2026 || (n >= 0x2018 && n <= 0x201d))
        ) else {
        fail("unsupported script or character " + c.to_string())
      }
      guard self.glyphs.get(n) is Some((_, w)) && w > 0 else {
        fail("missing glyph " + c.to_string())
      }
      ignore(self.cid(n))
    }
  }
  // All appearances for this revision point to one reserved Type0 dictionary.
  if self.resource is Some(id) {
    return id
  }
  let id = doc.add_object(PdfDictionary([]))
  self.resource = Some(id)
  id
}

///|
/// A CID identifies the input character even when several share a glyph.
fn Face::cid(self : Face, n : Int32) -> Int32 raise {
  if self.cids.get(n) is Some(id) {
    return id
  }
  let cid = self.cids.length() + 1
  guard cid <= 65535 else { fail("too many distinct font characters") }
  self.cids[n] = cid
  cid
}

///|
fn Face::finish(
  self : Face,
  doc : @pdf.PdfDocument,
  source : Bytes,
) -> Unit raise {
  guard self.resource is Some(resource) else { return }
  let gids = self.cids.keys().map(n => self.glyphs[n].0).to_array()
  let (program, remap) = self.program(gids)
  let widths : Array[@syntax.PdfObject] = []
  let mapping : Array[Byte] = [0, 0]
  let cmap = StringBuilder()
  cmap.write_string(
    "/CIDInit /ProcSet findresource begin\n12 dict begin\nbegincmap\n/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def\n/CMapName /FerryUnicode def\n/CMapType 2 def\n1 begincodespacerange\n<0000> <FFFF>\nendcodespacerange\n",
  )
  let ordered = Array::make(self.cids.length(), 0)
  for n, id in self.cids {
    ordered[id - 1] = n
  }
  for i, n in ordered {
    let id = i + 1
    let (gid, w) = self.glyphs[n]
    let mapped = match remap {
      Some(m) => {
        guard m.get(gid) is Some(g) else { fail("unmapped subset glyph") }
        g
      }
      None => gid
    }
    mapping.push((mapped >> 8).to_byte())
    mapping.push((mapped & 255).to_byte())
    widths.push(PdfInteger(w))
    cmap.write_string("1 beginbfchar\n<\{hex4(id)}> <\{hex4(n)}>\nendbfchar\n")
  }
  cmap.write_string(
    "endcmap\nCMapName currentdict /CMap defineresource pop\nend end\n",
  )
  let unicode = doc.add_object(raw_stream(@utf8.encode(cmap.to_string())))
  let file = doc.add_object(raw_stream(program, font=true))
  let cid_map = doc.add_object(raw_stream(Bytes::from_array(mapping)))
  let base = @syntax.PdfNameObject(
    name(
      if self.subset {
        subset_name(source, resource)
      } else {
        "FerryTrueType"
      },
    ),
  )
  let descriptor = doc.add_object(
    PdfDictionary([
      (name("Type"), PdfNameObject(name("FontDescriptor"))),
      (name("FontName"), base),
      (name("Flags"), PdfInteger(4)),
      (name("FontBBox"), PdfArray(self.bbox.map(x => @syntax.PdfInteger(x)))),
      (name("Ascent"), PdfInteger(self.ascent)),
      (name("Descent"), PdfInteger(self.descent)),
      (name("CapHeight"), PdfInteger(self.ascent)),
      (name("StemV"), PdfInteger(80)),
      (name("ItalicAngle"), PdfInteger(0)),
      (name("FontFile2"), PdfIndirect(file)),
    ]),
  )
  let child = doc.add_object(
    PdfDictionary([
      (name("Type"), PdfNameObject(name("Font"))),
      (name("Subtype"), PdfNameObject(name("CIDFontType2"))),
      (name("BaseFont"), base),
      (name("FontDescriptor"), PdfIndirect(descriptor)),
      (name("CIDToGIDMap"), PdfIndirect(cid_map)),
      (name("W"), PdfArray([PdfInteger(1), PdfArray(widths)])),
      (
        name("CIDSystemInfo"),
        PdfDictionary([
          (name("Registry"), PdfString(b"Adobe")),
          (name("Ordering"), PdfString(b"Identity")),
          (name("Supplement"), PdfInteger(0)),
        ]),
      ),
    ]),
  )
  doc.add_object_given_number(
    resource,
    PdfDictionary([
      (name("Type"), PdfNameObject(name("Font"))),
      (name("Subtype"), PdfNameObject(name("Type0"))),
      (name("BaseFont"), base),
      (name("Encoding"), PdfNameObject(name("Identity-H"))),
      (name("DescendantFonts"), PdfArray([PdfIndirect(child)])),
      (name("ToUnicode"), PdfIndirect(unicode)),
    ]),
  )
}

///|
fn Face::layout(
  self : Face,
  s : String,
  width : Double,
  height : Double,
  start : Double,
  multi : Bool,
  q : Int32,
  fit : Bool,
) -> String raise {
  let mut size = start
  while size >= 6 {
    let rows = []
    let mut line = StringBuilder()
    let mut used = 0
    let mut overflow = false
    for c in s {
      if c == '\n' {
        rows.push((line.to_string(), used))
        line = StringBuilder()
        used = 0
        continue
      }
      guard self.glyphs.get(c.to_int()) is Some((_, w)) else {
        fail("missing glyph")
      }
      if (used + w).to_double() * size > 1000 * (width - 4) {
        if !multi || used == 0 || w.to_double() * size > 1000 * (width - 4) {
          overflow = true
          break
        }
        rows.push((line.to_string(), used))
        line = StringBuilder()
        used = 0
      }
      line.write_string(hex4(self.cid(c.to_int())))
      used += w
    }
    rows.push((line.to_string(), used))
    let lead = size * 1.2
    if !overflow && rows.length().to_double() * lead <= height - 4 {
      let out = StringBuilder()
      out.write_string("BT /FerryCJK \{size} Tf 0 g ")
      for i, row in rows {
        let free = width - 4 - row.1.to_double() * size / 1000
        let x = 2.0 + free * q.to_double() / 2
        let y = height - 2 - size - i.to_double() * lead
        out.write_string("1 0 0 1 \{x} \{y} Tm <\{row.0}> Tj ")
      }
      return out.to_string() + "ET"
    }
    if !fit {
      break
    }
    size -= 0.25
  }
  fail("embedded text would overflow")
}
