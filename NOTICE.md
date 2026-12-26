# Sources

Chinese example tested with Ma Shan Zheng Regular, Copyright 2018 The Ma Shan Zheng Project Authors, SIL OFL 1.1, https://github.com/google/fonts/tree/main/ofl/mashanzheng (not redistributed). Sample values are illustrative. The localized PDF is generated from this project's choices.pdf by samples/make_localized.mbtx. Its Chinese field assignments, CSV, reset data and verification cases are project-authored under MIT.

Comb semantics also refer to https://pdf-lib.js.org/docs/api/classes/pdftextfield#enablecombing (pdf-lib, MIT). FDF value exchange refers to Adobe's Forms overview and the Forms Data Format section of its PDF reference: https://opensource.adobe.com/dc-acrobat-sdk-docs/library/overview/Overview_Forms.html. The existing pdflite dependency supplies syntax/classic-xref IO; FDF workflow logic and tests are project-authored. No additional implementation or fixture code is copied.

Additional format reference: Adobe's public PDF 1.7 reference / ISO 32000-1:2008, section 12.7: https://opensource.adobe.com/dc-acrobat-sdk-docs/pdfstandards/PDF32000_2008.pdf. The reference is not redistributed; no text or implementation is copied. FormFerry documents its own stricter completion policy separately.

Project code is a new implementation of the AcroForm workflow. PDF syntax, object IO and incremental writing use moonbitlang/pdflite 0.4.4, Apache-2.0, https://github.com/moonbitlang/pdflite. Its `subsetter` package supplies TrueType outline rewriting and composite dependency expansion for PDF embedding. FormFerry builds the document character map, widths and extraction tables. Font permissions follow the [OpenType OS/2 fsType flags](https://learn.microsoft.com/en-us/typography/opentype/spec/os2#fstype). The library is consumed as a dependency; its implementation is not copied here.

Semantic references: https://pdf-lib.js.org/docs/api/classes/pdfform (pdf-lib, MIT) and https://pypdf.readthedocs.io/en/stable/user/forms.html (pypdf, BSD-3-Clause). No implementation or fixtures from those projects have been copied. The small PDF in unit tests is a project-authored structural fixture.

Choice-list semantics were also compared with https://pdf-lib.js.org/docs/api/classes/pdfoptionlist and its linked PDFAcroChoice source (pdf-lib, MIT). The measured full-list appearance and refusal of scrolling are FormFerry's implementation profile; no upstream implementation or test fixture was copied. CSV syntax refers to https://www.rfc-editor.org/rfc/rfc4180; the private decoder and its tests were authored for the form import workflow.

Native/Wasm file IO and CLI verification scripts use moonbitlang/async 0.22.9, Apache-2.0, https://github.com/moonbitlang/async. Transitive dependency source and notices remain in their published packages (pdflite also depends on x). The project registration template and its generator are original project fixtures under MIT. Sample project metadata comes from this repository's public name, owner and URL; the checkbox is illustrative.

External rotation test input [AcroFormsRotation.pdf](https://raw.githubusercontent.com/apache/pdfbox/1a25632d28d3209f46660fc202f41938d359ab58/pdfbox/src/test/resources/org/apache/pdfbox/pdmodel/interactive/form/AcroFormsRotation.pdf) comes from Apache PDFBox ([Apache-2.0](https://github.com/apache/pdfbox/blob/1a25632d28d3209f46660fc202f41938d359ab58/LICENSE.txt)). The sample is fetched separately. No PDFBox files are distributed. The matrix and multiline tests use project-authored objects.

The optional print regression invokes the external [Poppler utilities](https://poppler.freedesktop.org/) (GPL-2.0-or-later) as separate programs. No binaries or source from Poppler are distributed here.
