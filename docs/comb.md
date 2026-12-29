# Fixed character cells

Text fields carrying Comb and a positive inherited MaxLen (at most 4096) place each printable ASCII character in its own equally spaced cell. This supports reference codes, postal codes and fixed-length application identifiers. Stored text, including spaces and escaped PDF punctuation, is unchanged. `/Q` selects left, centered or right placement within the available cells.

Comb cannot be combined with multiline, password or rich-text flags. Missing/invalid MaxLen, excess characters and cells too narrow for the font fail explicitly. `fit_text=true` may shrink characters using the same 6pt floor; it never drops characters. No cell borders or template artwork are invented.

Comb accepts either or both viewer flags DoNotSpellCheck and DoNotScroll, in addition to the standard ReadOnly, Required and NoExport bits. The original flags survive filling. Read-only fields still cannot be edited. FileSelect and unknown flags remain unsupported. Check `supported` and `writable` in the schema before mapping inputs. See [PDF 32000-1, Table 228](https://opensource.adobe.com/dc-acrobat-sdk-docs/standards/pdfstandards/pdf/PDF32000_2008.pdf#page=451).

To exercise all three alignments, download [CombTest.pdf](https://raw.githubusercontent.com/apache/pdfbox/1a25632d28d3209f46660fc202f41938d359ab58/pdfbox/src/test/resources/org/apache/pdfbox/pdmodel/interactive/form/CombTest.pdf) from Apache PDFBox ([Apache-2.0](https://github.com/apache/pdfbox/blob/1a25632d28d3209f46660fc202f41938d359ab58/LICENSE.txt), external sample, not redistributed). Its fields use `/Ff 29360128`. Save the following as `codes.json`.

```json
{"PDFBoxCombLeft":"A123","PDFBoxCombMiddle":"B123","PDFBoxCombRight":"C123"}
```

```sh
moon run bin/formferry --target wasm -- complete CombTest.pdf codes.json filled.pdf
moon run bin/formferry --target wasm -- values filled.pdf
moon run bin/formferry --target wasm -- flatten filled.pdf static.pdf
```

The three original values remain `abcdefgh`. The new codes appear left, center and right in the second column. The static page retains both columns.

Use ordinary text values through `fill`, JSON or CSV. Run `moon run bin/formferry --target wasm -- fill samples/choices.pdf samples/comb.json NEW.pdf` after generating the templates. The third page displays the illustrative eight-character reference FORM2026. `moon run samples/verify.mbtx wasm` exercises this example. Semantic reference: [pdf-lib comb text fields](https://pdf-lib.js.org/docs/api/classes/pdftextfield#enablecombing), MIT. Implementation and fixtures are authored under MIT; no upstream code copied.
