# Chinese fields, choice labels and text

## Field mapping

Read the full names from `form.fields()` or the CLI schema. PDF field names, choice exports and labels accept printable ASCII or BOM-prefixed UTF-16BE. Matching uses decoded strings exactly, without trimming or normalization. A period separates path components. Empty components, literal periods in PDF partial names and duplicate full paths fail.

For `samples/localized.pdf`, `form.choice_options("申请.配送")` returns `[("普通", "普通配送"), ("快", "快速配送")]`. Send `{"申请.配送":{"select":"快"}}` to store `快` and draw `快速配送`. Labels may repeat. Exports must be unique. The same paths and exports work in CSV, JSON and FDF. Radio buttons still use ASCII appearance names.

## Drawing and exchange

Use `Form::open(pdf, font=ttf)` or run this command from the repository root.

    moon run bin/formferry --target wasm -- fill-font samples/project.pdf samples/zh.json MaShanZheng-Regular.ttf new.pdf

For preflight, reset, FDF import, JSON and CSV batches, prefix the command with `--font FILE.ttf` as shown below.

    moon run bin/formferry --target wasm -- --font MaShanZheng-Regular.ttf batch-csv-complete samples/choices.pdf samples/zh.csv output

Use a trusted static glyf TrueType file up to 16 MiB with editable embedding rights. A fill or reset collects characters across edited widgets and shares one embedded Type0 font per revision. Each character has its own CID and ToUnicode entry. Characters may share an outline. The writer subsets used glyphs and their composite dependencies, verifies the resulting advance widths and maps CIDs to new glyph IDs. A no-subsetting flag keeps the full font. Prohibited editable embedding fails. A dropdown draws the chosen label. Lists measure and draw every row, including unselected rows and cleared lists. If any label in a list needs the embedded font, it must cover all rows. ASCII-only appearances continue to use Courier. Appearance streams use horizontal CID glyphs, measured advances and ToUnicode. Keep the same font when regenerating appearances. Arbitrary viewer edits may use the template's default font. No shaping, supplementary writing, variable fonts, collections or Unicode Comb. Missing glyphs and overflow fail. Output must reopen within the 32 MiB limit.

The values and export-fdf commands preserve BOM-prefixed UTF-16BE text fields, including supplementary characters. Malformed surrogates and disallowed controls fail. Reading names, inspecting options and exporting values need no font. Reading Unicode does not guarantee font coverage for writing.

## Run the three-page example

Download [Ma Shan Zheng Regular](https://raw.githubusercontent.com/google/fonts/main/ofl/mashanzheng/MaShanZheng-Regular.ttf) under the [SIL Open Font License](https://github.com/google/fonts/blob/main/ofl/mashanzheng/OFL.txt) to the repository root. The tested SHA-256 digest is `6d2546bb189c732a8ca29af9e22457b152387d158aa459e4ac2ce1e51788b7fb`. Use fresh output paths. The verification script expects this subsettable sample font.

```sh
moon run bin/formferry --target wasm -- --font MaShanZheng-Regular.ttf batch-csv-complete samples/localized.pdf samples/localized.csv _build/zh
moon run bin/formferry --target wasm -- values _build/zh/0001.pdf
moon run bin/formferry --target wasm -- flatten _build/zh/0001.pdf _build/static.pdf
```

In the first PDF, page two shows 快速配送 and highlights 紧急. Page three highlights 使用说明 and 接口文档. Flattening reuses the saved appearances. The template keeps the original English page captions.

After `moon build --target wasm`, run `moon run samples/verify_localized.mbtx wasm MaShanZheng-Regular.ttf` for a self-check that also covers missing fonts, whitespace-only Required text, FDF reimport and selective reset. Use `native` in place of `wasm` on a configured native toolchain.
