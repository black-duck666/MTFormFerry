# Static delivery copies

Use Form::open(bytes).flatten() or run the following after the batch in [Unicode](unicode.md):

    moon run bin/formferry --target wasm -- flatten output/0001.pdf archive.pdf

Use a reviewed PDF with current normal appearances. This draws the selected Form XObjects in page annotation order and removes widget and AcroForm references in the current revision. It keeps unrelated annotations, which may overlay page content. It trusts existing text appearance artwork. It cannot reconstruct stale appearances. Fill all unpainted fields first, including optional text fields with explicit empty strings.

Only untagged forms with indirect visible widgets, positive rectangles and usable Form XObject appearances are supported. A six-number Matrix may rotate, translate, scale, reflect or shear the appearance. The writer maps the four transformed BBox corners to the widget rectangle. The PDF reader applies the original Matrix inside the XObject. Singular or ill-conditioned matrices and placements outside the numeric profile fail. Existing multiline text may contain CR or CRLF when flattening. New multiline assignments still require LF. Hidden or conditional controls, missing appearances, inconsistent button states and orphan widgets fail. The result is incremental. Earlier values remain in the file. This does not provide redaction, tamper protection or PDF/A certification.

For an independent check run pdfinfo (Form should be none), pdftotext and pdftoppm -png -r 110 on both inputs with distinct output prefixes. Compare every corresponding page. The sample with Ma Shan Zheng produced identical PNGs on all three pages with Poppler 26.09.

## Rotated fields on two pages

Download [AcroFormsRotation.pdf](https://raw.githubusercontent.com/apache/pdfbox/1a25632d28d3209f46660fc202f41938d359ab58/pdfbox/src/test/resources/org/apache/pdfbox/pdmodel/interactive/form/AcroFormsRotation.pdf) from Apache PDFBox. Its SHA-256 is `43e770cb78cfc976b3b951f7acd068cc8e7dc5260b728d9a22745cc45dd7b01f`. Run from the repository root with fresh destinations.

```sh
moon run bin/formferry --target wasm -- flatten AcroFormsRotation.pdf static.pdf
pdfinfo static.pdf
mutool show static.pdf pages/1/Annots pages/2/Annots trailer/Root/AcroForm
```

Both pages remain. The 32 widgets disappear and all three queried entries return null. Poppler 26.09 and MuPDF 1.19 each produced unchanged extracted text for this sample. At 110 dpi Poppler produced identical PNGs on both pages. MuPDF produced an identical first page and 33 differing pixels in a 6 by 7 area of the second page. Other resolutions also showed raster differences in MuPDF. The appearance mapping preserves the original artwork without guaranteeing identical rasterization.
