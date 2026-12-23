# Verification record

The core suite ran 69 tests per target with moon 0.1.20261023 and moonc 0.10.17+d971670cd. Wasm, Wasm-GC and JavaScript ran on Windows. Native ran under Ubuntu 22.04 in WSL with GCC. Each target passed `moon check`, `moon build` and `moon test` with `--deny-warn`. GCC issued warnings in C sources from async and pdflite. The local native run covers Linux only.

## Reproduce

Run `moon update`, `moon fmt --check`, `moon info` and `git diff --exit-code -- form/pkg.generated.mbti`. Choose a target from `wasm`, `wasm-gc`, `js` and `native` for each command below.

```sh
moon check --target wasm --deny-warn
moon build --target wasm --deny-warn
moon test --target wasm --deny-warn
```

The file CLI supports Wasm and native. Run `moon run samples/verify.mbtx wasm` for the [registration example](../samples/README.md). It exercises form generation, template metadata, fitting, Comb cells, JSON and CSV batches, FDF value exchange, reset, locking, flattening and recovery from invalid input. Existing outputs and failed batch destinations are checked explicitly.

Run [the Chinese example](unicode.md) with the font listed in [NOTICE.md](../NOTICE.md). The localized CLI checks passed on Wasm and Linux native. The verification script tests refusal without the required font, whitespace-only Required text, batch delivery, byte-identical PDF regeneration from FDF, selective reset and removal of the interactive form. The template regenerated with the same SHA-256 digest on both systems.

## Boundaries and rendering

The core tests include inherited values and flags, repeated widgets, cyclic field trees, duplicate keys, malformed UTF-16, same-named fields under different parents, repeated labels with distinct exports, missing glyphs, appearance sizing, selection order and deterministic output. [Scope](scope.md) describes the supported inputs.

Local CLI checks used padded templates to exercise the 32 MiB PDF and 64 MiB aggregate batch limits. Each limit and one byte below it succeeded. One byte above it failed without publishing the destination. A valid batch then reused the rejected path.

Poppler 26.09.0 opened the localized example. Corresponding PNGs from all three pages of the editable and flattened first record matched byte for byte. The selected shipping label, highlighted priority and two selected material rows were visually checked. The renderer reported missing optional local fonts Symbol and ArialUnicode. The example uses embedded Chinese glyphs. This comparison covers the authored template and tested renderer only.

## Earlier checks

An [earlier CI run](https://github.com/black-duck666/MTFormFerry/actions/runs/40793347076) executed all six matrix jobs including macOS and Windows native. That run predates the localized choices.

The public [pdf-lib character sheet](https://pdf-lib.js.org/assets/dod_character.pdf) previously exercised refusal of unsupported field actions. It was neither modified nor redistributed. Earlier Poppler checks also covered the registration checkbox, fitted notes, separate reference-code cells and selection reset.
