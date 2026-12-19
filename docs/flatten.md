# Static delivery copies

Use Form::open(bytes).flatten() or run the following after the batch in [Unicode](unicode.md):

    moon run bin/formferry --target wasm -- flatten output/0001.pdf archive.pdf

Use a reviewed PDF with current normal appearances. This draws the selected Form XObjects in page annotation order and removes widget and AcroForm references in the current revision. It keeps unrelated annotations, which may overlay page content. It trusts existing text appearance artwork. It cannot reconstruct stale appearances. Fill all unpainted fields first, including optional text fields with explicit empty strings.

Only untagged forms with indirect visible widgets, positive rectangles and identity appearance matrices are supported. Hidden or conditional controls, missing appearances, inconsistent button states and orphan widgets fail. The result is incremental. Earlier values remain in the file. This does not provide redaction, tamper protection or PDF/A certification.

For an independent check run pdfinfo (Form should be none), pdftotext and pdftoppm -png -r 110 on both inputs with distinct output prefixes. Compare every corresponding page. The sample with Ma Shan Zheng produced identical PNGs on all three pages with Poppler 26.09.
