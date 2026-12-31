# FormFerry · 笺舟

Install the library with `moon add black-duck666/formferry@0.1.2` and import `"black-duck666/formferry/form"` in your package's `moon.pkg`. For the CLI examples below, run the commands from a source checkout.

Fill existing PDF AcroForms from MoonBit or the command line. [JSON snapshots](docs/values.md) and [FDF exchange](docs/fdf.md) preserve cleared radio and choice fields across templates with preselected values. Omit a key to keep the existing selection or use `{"shift":{"clear":true}}` to remove it.

[Flatten a completed form](docs/flatten.md) into a static copy with `flatten FILLED.pdf NEW.pdf`. Existing rotated and scaled appearance streams are placed using their transformed bounds.

[Chinese forms](docs/unicode.md) support hierarchical field names, stored exports and visible labels. Try `moon run bin/formferry --target wasm -- schema samples/localized.pdf` without a font. Supply a static TrueType font to draw Han text or labels.

[Comb fields](docs/comb.md) fill fixed character cells for identifiers and reference codes, honoring MaxLen, alignment and optional fitting.

[Preflight validation](docs/validate.md) reports multiple field errors in one pass before saving, including optional Required checks against candidate values.

Use `check FILLED.pdf` to review required fields and `check-print FILLED.pdf` before sending a filled form to print. The latter also tests all widgets and a static conversion in memory. See [completion and printing](docs/completion.md).

[Template metadata](docs/schema.md) exports real field constraints and choice labels for building an input mapper or review screen.

[FDF value exchange](docs/fdf.md) exports and imports a strict values-only FDF 1.2 profile, feeding the same verified PDF workflow.

[Read-only completion](docs/lock.md) marks selected fields read-only while preserving values and appearances; it is a viewer hint, not tamper protection. Run the CLI with `help` to list all workflows.

[Template alignment](docs/alignment.md) preserves left, centered and right-aligned text, including inherited settings and each multiline row.

[Optional text fitting](docs/fit.md) shrinks overflowing text down to a 6pt floor while retaining the exact value; the default still rejects overflow.

[Reset to defaults](docs/reset.md) restores selected fields to PDF defaults or explicit empty states, regenerates appearances and verifies readback before publication.

[Value snapshots](docs/values.md) export existing supported values as deterministic JSON for review and reuse; inconsistent button appearances and unsupported controls are refused.

[Completion checks](docs/completion.md) distinguish drafts from completed applications: list missing Required fields, or fill with `complete=true` before publishing an individual PDF or a batch.

[CSV batches](docs/csv.md) turn headered spreadsheet exports into typed records and verified PDFs, with explicit checkbox/choice conversion and whole-batch failure.

Radio groups are supported through `Selected(export_name)` or JSON `{"answer":{"select":"No"}}`. Discover actual exports with `form.choices("answer")`; see [radio groups](docs/radio.md). Existing on/off appearances are reused and all widgets are synchronized.

[Dropdowns](docs/dropdown.md) and [single-selection lists](docs/listbox.md) use `Selected(export)`. [Multi-selection lists](docs/multiselect.md) use `Selections(exports)` and highlight each selected row. Stored exports and visible labels are handled separately; editable controls and list overflow are rejected.

[Multiline text](docs/multiline.md) accepts explicit LF newlines on Multiline fields, preserves the stored value, measures hard wrapping and refuses vertical overflow. Single-line behavior remains unchanged.

[Paired delivery](docs/batch.md#editable-and-static-pairs) produces a completed interactive PDF and a static copy for every JSON or CSV record. Every widget must have the PDF Print flag enabled. Use `form.deliver_batch(records)`, `batch-pairs` or `batch-csv-pairs`.

[Batch filling](docs/batch.md) accepts 1..32 JSON records, verifies every output and publishes a new directory only after the whole batch succeeds. No failed records are skipped.

Fill existing PDF AcroForm controls from MoonBit. Checkboxes and radio groups select existing appearance states; ASCII-only appearances use Courier. Mixed Han and ASCII appearances use the supplied font. Saving appends an incremental update and retains the original bytes. Other controls remain untouched and cannot be filled.

Import `black-duck666/formferry/form`. Open bytes with `Form::open`, inspect `fields()`, then call `fill({ "approved": Checked(true) })`. Each call returns new bytes; failures do not alter the input or the reusable Form. Unknown names, read-only fields, ambiguous checkbox appearances, XFA, signature fields and calculated forms fail explicitly. Use the exact path returned by `fields()`, for example `申请.配送`. The method `choice_options(name)` returns ordered (export, label) pairs for dropdowns and lists. Do not use with hostile inputs without host resource limits; dependency parsing occurs before form-tree limits.

This is an AcroForm semantic layer over `moonbitlang/pdflite@0.4.4`, not a PDF renderer. No OCR, scanned-form detection, encryption, signatures, or JavaScript execution is implemented. A field value alone is insufficient: checkbox `/V` and every widget `/AS` must agree with existing `/AP` states.

Run `moon test --target wasm -j 3`, or select `wasm-gc`, `js`, `native`. Native tests require a configured C toolchain. Use MSVC on Windows. Formatting and API files are produced by `moon fmt` and `moon info`.

For actual files, run `moon run bin/formferry --target wasm -- fields INPUT.pdf`, then `moon run bin/formferry --target wasm -- fill INPUT.pdf VALUES.json NEW.pdf`. A mapping accepts strings, booleans and `{ "select": "export" }` selectors. `batch INPUT.pdf RECORDS.json NEW_DIRECTORY` accepts an array of mappings. Existing output paths are refused. See [the complete example](samples/README.md); run `moon run samples/verify.mbtx wasm` for success, readback, overwrite rejection and recovery checks. A native CLI uses the same arguments with `--target native`.

Use moon 0.1.20261218 and moonc/core 1.0.0-rc3+59b6157b9 with pdflite 0.4.4 and async 0.22.9. From a source checkout, run `moon update`, `moon build --target wasm -j 3` and `moon run samples/verify.mbtx wasm`. Look for `CLI verified`. See [verification](docs/verification.md) for target coverage and the print check.

Without a supplied font, text uses an explicit plain style: black Courier, template `/Q` horizontal alignment, up to 12pt with 2pt horizontal inset. This replaces the edited widget's normal appearance, rather than preserving its original typography. Printable ASCII (plus LF on Multiline fields) only; password/rich-text flags, rotated controls, rollover/down appearances, MaxLen violations and overflow fail. Comb has a dedicated fixed-cell profile. Without a font, non-ASCII text is rejected before any file is written. This profile does not promise arbitrary PDF or font compatibility.

Roadmap: scrolling and additional scripts; richer text styling. Capabilities are delivered as complete tested slices.
