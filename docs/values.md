# Reuse existing values

Run `moon run bin/formferry --target wasm -- values completed.pdf` to print a JSON mapping, or call `form.values_json()` in MoonBit. Use that mapping with `values_from_text` and `fill` against a fresh copy of the same template. This supports reviewing or correcting an application without retyping all existing values.

Values follow source field order. Text is escaped as JSON, checkboxes become booleans and selections become `{"select":"export"}`. Absent text and checkbox values are omitted, distinct from an explicit empty string or unchecked value. Read-only fields are exported but cannot be written back through `fill`. Exclude them deliberately when applying to another template. This is not a complete document backup.

An unselected radio group, dropdown or list exports `{"clear":true}` even when the field has no stored value. This overwrites a fresh template's preselection. A missing input key still leaves that field untouched. Earlier snapshots that omitted an empty choice cannot recover that intent. Re-export the source PDF before replaying them.

For example, `{"shift":{"clear":true}}` corresponds to `ClearSelection` in MoonBit. Use `fill` for a draft. A required empty choice fails `complete` and `check`. The command ignores defaults, unlike `reset`, and rejects text, checkboxes and read-only controls. `value("shift")` returns `None` after clearing.

The snapshot refuses unsupported field kinds, invalid current value encodings, unknown choice exports, contradictory choice indices and disagreement between button values and widget appearance states. It never silently skips unsupported controls. Existing `value(name)` remains a targeted read operation. The CLI writes JSON only to stdout, so callers choose their own output handling.
