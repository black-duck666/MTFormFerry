# Unicode text exchange

The values and export-fdf commands preserve BOM-prefixed UTF-16BE text fields, including supplementary characters. Malformed surrogates and disallowed controls fail. Field names and choice exports remain printable ASCII. Reading Unicode does not guarantee font coverage for writing.
