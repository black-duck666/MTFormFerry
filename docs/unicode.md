# Unicode text exchange

Use Form::open(pdf, font=ttf) or run from the repository root:

    moon run bin/formferry --target wasm -- fill-font samples/project.pdf samples/zh.json MaShanZheng-Regular.ttf new.pdf

For preflight, reset, FDF import, JSON and CSV batches, prefix the command with --font FILE.ttf. Example:

    moon run bin/formferry --target wasm -- --font MaShanZheng-Regular.ttf batch-csv-complete samples/choices.pdf samples/zh.csv output

Use a trusted static glyf TrueType file up to 16 MiB with editable embedding rights. The full file is embedded once per fill for mixed Han/ASCII plain and multiline fields. Appearance streams use horizontal CID glyphs, measured advances and ToUnicode. Keep the same font when regenerating appearances. Arbitrary viewer edits may use the template's default font. No shaping, supplementary writing, variable fonts, collections, Unicode Comb or Unicode option labels. Missing glyphs and overflow fail. Output must reopen within the 32 MiB limit.

The values and export-fdf commands preserve BOM-prefixed UTF-16BE text fields, including supplementary characters. Malformed surrogates and disallowed controls fail. Field names and choice exports remain printable ASCII. Reading Unicode does not guarantee font coverage for writing.
