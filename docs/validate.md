# Review all field errors before saving

Opening a template checks the field tree in both directions. Each field or separate widget listed in a parent's `/Kids` must point back to that same indirect object through `/Parent`. Top-level fields must omit `/Parent`. For a mismatch, repair the references in the template before filling it.

Choice decoding errors use one-based option positions. For example, `route.port: /Opt[2] label` identifies the display string of the second option. The other roles are `export` for the stored identifier and `value` for a single string used in both places.

`form.validate(values, complete=true)` returns `Array[ValidationIssue]` with field names and actionable messages, instead of stopping at the first incorrect value. It uses the actual field writers for flags, choices, MaxLen, appearances and layout. Required checks evaluate supplied candidate values and untouched existing values. Failed scratch writes are discarded before validating another field; neither the original bytes nor reusable Form change.

Known fields appear in template order, followed by unknown names in lexical order, independent of map insertion order. A bad update produces one issue for that field; it is not also reported as missing. `complete=false` permits drafts, and `fit_text=true` uses the existing fitting policy. Opening/parsing errors still raise; this API checks semantic/layout eligibility, not eventual serialization, filesystem errors or external acceptance.

Run `moon run bin/formferry --target wasm -- validate-complete samples/project.pdf samples/project.json`. JSON issues go to stdout, with nonzero exit when any issue exists; no PDF is written. Use `validate` for drafts. The trailing `--fit-text` is supported. This is intended for application review screens and batch input correction before calling fill.
