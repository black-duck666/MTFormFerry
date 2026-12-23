# Dropdown fields

Non-editable single-selection combo fields (`/FT /Ch`, Combo flag) use `Selected(export)` and JSON `{ "customer": { "select": "exp" } }`. `choices(name)` returns exports in source order. `choice_options(name)` pairs each export with its label. A string option has the same export and label; a two-string option retains its distinct display label. Filling writes `/V` and `/I`, renders the display label with Courier or a [supplied TrueType font](unicode.md) and retains the original option definitions.

Unknown or duplicate exports, empty option sets, malformed options, editable combos and multi-selection combos are rejected. Single-selection list boxes have a separate [full-list appearance profile](listbox.md). An unsuccessful choice does not publish output or poison the reusable Form. Runnable roundtrip and appearance tests are in `form/dropdown_wbtest.mbt`.
