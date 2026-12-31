///|
fn usage() -> String {
  (
    #|FormFerry commands: prefix fill, batch, validate or reset with --font FONT.ttf for Chinese text
    #|  flatten FILLED.pdf NEW.pdf
    #|  fields|values|schema|check|check-print INPUT.pdf
    #|  fill-font INPUT.pdf VALUES.json FONT.ttf NEW.pdf [--fit-text]
    #|  validate|validate-complete INPUT.pdf VALUES.json [--fit-text]
    #|  fill|complete INPUT.pdf VALUES.json NEW.pdf [--fit-text]
    #|  batch|batch-complete INPUT.pdf RECORDS.json NEW_DIRECTORY [--fit-text]
    #|  batch-csv|batch-csv-complete INPUT.pdf RECORDS.csv NEW_DIRECTORY [--fit-text]
    #|  batch-pairs INPUT.pdf RECORDS.json NEW_DIRECTORY [--fit-text]
    #|  batch-csv-pairs INPUT.pdf RECORDS.csv NEW_DIRECTORY [--fit-text]
    #|  reset INPUT.pdf NAMES.json NEW.pdf [--fit-text]
    #|  lock|lock-complete INPUT.pdf NAMES.json NEW.pdf
    #|  export-fdf INPUT.pdf NEW.fdf
    #|  fill-fdf INPUT.pdf VALUES.fdf NEW.pdf [--fit-text]
    #|Existing output paths are refused. See docs/ for exact format profiles.
  )
}
