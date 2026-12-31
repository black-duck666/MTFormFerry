# Drafts and completed applications

Completion checks the final value of each required field. Retained text must satisfy the same flag, length and Comb limits as a new assignment, including inherited MaxLen and the 4096 UTF-16 code unit limit. Valid read-only text needs no new font or appearance. Supply a valid replacement for an overlong writable value to repair it.

Every required widget must occur exactly once in the page annotations, have a positive rectangle and pass the visibility checks used for flattening. Drafts can still contain hidden fields. A screen-only widget with the Print bit clear can pass ordinary completion.

Required widgets must overlap the visible page with positive area. FormFerry intersects the inherited or local `/MediaBox` and `/CropBox` with the widget rectangle. Touching the outside edge fails. Partial overlap is allowed and may still clip text. An explicit widget `/P` must reference the page containing the widget in `/Annots`. Omitting `/P` is supported.

For required dropdowns and lists, each selected display label must contain a non-whitespace character. Blank unselected placeholders are allowed. Drafts and value exchange preserve the original exports. Choose a visible option or correct the template before delivery.

## Before printing

Flattening, print preflight and paired delivery apply these placement and label checks to optional controls too. For a placement error, locate the widget and page by PDF object number and repair the rectangle, page boxes or page reference.

Run `moon run bin/formferry --target wasm -- check-print completed.pdf` or call `form.check_print()`. This first checks completion, then attempts the same static conversion as paired delivery, including Print flags and normal appearances for optional controls. Failure raises or exits nonzero. No file is written. The conversion allocates a temporary PDF in memory. These structural checks cannot guarantee that a viewer renders the expected artwork or that a physical printer reproduces it.

`form.fill(values)` keeps draft behavior. Use `form.fill(values, complete=true)` to refuse a PDF whose Required fields remain missing after all updates. Existing values and inherited field flags/values count; callers need not resend an already-filled value. `form.missing_required()` returns every missing name in field order for a review screen. A required control outside the supported profile raises instead of being silently treated as complete. Read-only Required fields also count and must already be populated.

The explicit FormFerry policy requires at least one non-whitespace character in text (`Char::is_whitespace`, including U+3000 and U+00A0), checked checkboxes and a valid selected export for radio/dropdown fields. It does not infer legal consent or application acceptance. This application-level completion policy is stricter than merely checking that `/V` exists. It applies to all Required flags, including NoExport fields; it is not a PDF SubmitForm implementation.

Omitting a key retains its previous value. An empty string clears text in a draft. JSON null is invalid. A value containing only whitespace fails completion, even when inherited or read-only. Spaces in a nonblank name such as `李　明` are preserved. The character and font restrictions on writing still apply.

Run `moon run bin/formferry --target wasm -- check completed.pdf` for a nonzero exit and named missing fields, or `complete samples/project.pdf samples/project.json NEW.pdf` to validate before writing. The authored sample marks project and owner Required. `batch-complete INPUT.pdf RECORDS.json NEW_DIRECTORY` and `fill_batch(records, complete=true)` enforce the same policy for every record; any failure rejects the entire batch. `moon run samples/verify.mbtx wasm` exercises success, incomplete refusal without file creation and subsequent recovery.
