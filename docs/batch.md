# Batch fill

`records_from_text(source)` reads a JSON array of named-value objects. `form.fill_batch(records)` produces independent PDFs in input order, reopening each result to verify assigned values. Any malformed record, unsupported field/value or layout failure aborts the whole operation and identifies the record. Limits are 1..32 records, the existing per-field limits and 32 MiB per encoded PDF and 64 MiB of combined encoded output. Limits include the original revision and embedded fonts. A budget error identifies the first record that would exceed the limit. Split the batch or reduce the source file size.

```
moon run samples/make_template.mbtx
moon run samples/make_choices.mbtx
moon run bin/formferry --target wasm -- batch samples/choices.pdf samples/batch.json _build/registrations
```

The directory must not already exist. Outputs are `0001.pdf`, `0002.pdf`, etc. All records are prepared before disk output. The CLI exclusively creates a sibling `.formferry-part` directory, synchronizes and closes each file, then renames the directory without replacement. Errors clean up only the files created by this invocation. Existing destinations/staging directories are not removed. This provides publication isolation, not a claimed guarantee against power loss.

Use this for registration packets, maintenance records or repeated application forms. It is not CSV guessing, mail delivery, arbitrary template generation or a PDF merge operation. Run `moon run samples/verify.mbtx wasm` for an end-to-end batch success/overwrite/rejected-record check; native CI runs the same workflow.

## Editable and static pairs

Use `form.deliver_batch(records, fit_text=true)` for completed submissions. Each returned `Delivery` contains a one-based `record`, the verified `editable` PDF and its `flattened` bytes. Fitting defaults to off. The static copy is derived from that exact editable revision and retains its history. The 64 MiB batch budget counts both copies. Each PDF is limited to 32 MiB.

```sh
moon run bin/formferry --target wasm -- --font MaShanZheng-Regular.ttf batch-csv-pairs samples/localized.pdf samples/localized.csv _build/submissions
```

Get the font from [the Chinese example](unicode.md). Each record produces matching names such as `0001.pdf` and `0001-static.pdf`. For a JSON array run `batch-pairs INPUT.pdf RECORDS.json NEW_DIRECTORY`. Both commands accept a trailing `--fit-text`. Existing batch commands retain their single-copy behavior.

Every Required field must be complete. Optional controls without a saved appearance must also receive a value before flattening, even if just an empty text string. If any record fails, the caller receives an error and no directory is published. A diagnostic such as `record 2, static` identifies where flattening failed. Correct that field and retry the same destination. Existing output or staging directories are refused.

### Printing both copies

Paired delivery checks every widget, including unedited ones, for the PDF annotation Print bit (4 in /F, independent of /Ff). Missing or clear bits fail with the record, field and widget number. Set Print in the source template when both copies should print. For screen-only fields use the existing single-copy workflows. Standalone flattening still draws visible appearances into printable page content. Review the template before choosing that operation. The library never silently enables printing on an external widget. Print flags alone cannot guarantee matching output on every device.
