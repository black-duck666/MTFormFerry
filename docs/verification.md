# Verification record

The current toolchain is moon 0.1.20261218 and moonc/core 1.0.0-rc3+59b6157b9. CI runs strict checks, builds and tests on Wasm, Wasm-GC, JavaScript and native with pdflite 0.4.4 and async 0.22.9. The generated interface exposes Form as an opaque type. Construct it with `Form::open` and use the public methods to inspect or fill fields.

## Print regression

Install Poppler utilities and obtain [Ma Shan Zheng](unicode.md). Run `moon run samples/verify_print.mbtx MaShanZheng-Regular.ttf`. The script generates two pairs from choices.pdf and zh.csv, sends both versions through pdftocairo -pdf, checks Chinese names and addresses with pdftotext and compares all six page pairs using pdftoppm at 96 dpi. Output goes to a temporary directory shown at startup. Expect `Verified two print pairs across six pages`. Poppler 26.09.0 passed on Windows. This exercises PDF print rendering without a physical printer.

## Reproduce

Run `moon update`, `moon fmt --check`, `moon info` and `git diff --exit-code -- form/pkg.generated.mbti`. Choose a target from `wasm`, `wasm-gc`, `js` and `native` for each command below.

```sh
moon check --target wasm --deny-warn -j 3
moon build --target wasm --deny-warn -j 3
moon test --target wasm --deny-warn -j 3
```

CI uses three build jobs per runner. On a 32-thread Windows host, cold Wasm tests occasionally stopped during dependency compilation with default parallelism. Use the same job limit on a fresh checkout and keep the first failing command when reporting a build issue. On Windows the native async dependency requires MSVC.

The file CLI supports Wasm and native. Run `moon run samples/verify.mbtx wasm` for the [registration example](../samples/README.md). It exercises form generation, template metadata, fitting, Comb cells, JSON and CSV batches, FDF value exchange, reset, locking, flattening and recovery from invalid input. Existing outputs and failed batch destinations are checked explicitly.

Run [the Chinese example](unicode.md) with the font listed in [NOTICE.md](../NOTICE.md). The localized CLI checks passed on Wasm and Linux native. The verification script tests refusal without the required font, whitespace-only Required text, batch delivery, byte-identical PDF regeneration from FDF, selective reset and removal of the interactive form. The template regenerated with the same SHA-256 digest on both systems.

## Boundaries and rendering

The core tests include inherited values and flags, repeated widgets, cyclic field trees, duplicate keys, malformed UTF-16, same-named fields under different parents, repeated labels with distinct exports, missing glyphs, appearance sizing, selection order and deterministic output. [Scope](scope.md) describes the supported inputs.

Before the template and dependency update, local CLI checks used padded templates to exercise the 32 MiB PDF and 64 MiB aggregate batch limits. Each limit and one byte below it succeeded. One byte above it failed without publishing the destination. A valid batch then reused the rejected path.

For paired delivery the four files together measured 67,108,862 and 67,108,864 bytes in two successful runs. At 67,108,866 bytes the second record exceeded the shared limit and no destination appeared. The scripts check first, middle and last record errors, an occupied staging directory, retry, overwrite refusal and equivalence to separate fill and flatten operations. See [rotated appearances](flatten.md#rotated-fields-on-two-pages) for the external two-page example and renderer differences.

Poppler 26.09.0 opened the localized example. Corresponding PNGs from all three pages of the editable and flattened first record matched byte for byte. The selected shipping label, highlighted priority and two selected material rows were visually checked. The renderer reported missing optional local fonts Symbol and ArialUnicode. The example uses embedded Chinese glyphs. This comparison covers the authored template and tested renderer only.

## Font size example

A Windows Wasm CLI run repeated the first record of `samples/localized.csv` with Ma Shan Zheng. Times include process startup and file output. These single observations depend on the machine and font.

| Records | Whole font at 82bf5f5 | Shared subset |
| --- | --- | --- |
| 1 | 5,875,028 bytes in 377 ms | 33,569 bytes in 169 ms |
| 11 | 64,625,308 bytes in 2,424 ms | 369,259 bytes in 308 ms |
| 12 | rejected at record 12 in 1,853 ms | 402,828 bytes in 335 ms |
| 32 | rejected at record 12 in 1,203 ms | 1,074,208 bytes in 595 ms |

Poppler reported a single embedded CID TrueType subset with a Unicode mapping. Each of the three pages rendered identically to the full-font first record at 110 dpi.

## Earlier checks

An [earlier CI run](https://github.com/black-duck666/MTFormFerry/actions/runs/40793347076) executed all six matrix jobs including macOS and Windows native. That run predates the localized choices.

The public [pdf-lib character sheet](https://pdf-lib.js.org/assets/dod_character.pdf) previously exercised refusal of unsupported field actions. It was neither modified nor redistributed. Earlier Poppler checks also covered the registration checkbox, fitted notes, separate reference-code cells and selection reset.
