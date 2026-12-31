///|
async fn main {
  let all = @env.args()
  let (raw, font) = if all.get(1) == Some("--font") {
    guard all.length() >= 4 && @fs.file_size(all[2]) <= 16777216L else {
      fail("expected --font FILE.ttf before command, max 16 MiB")
    }
    guard [
      "fill", "complete", "batch", "batch-complete", "batch-csv", "batch-csv-complete",
      "validate", "validate-complete", "reset", "fill-fdf", "batch-pairs", "batch-csv-pairs",
    ].contains(all[3]) else {
      fail("--font requires a filling, validation or reset command")
    }
    (all[2:].to_owned(), Some(@fs.read_file(all[2]).binary()))
  } else {
    (all, None)
  }
  let fit_text = raw.get(raw.length() - 1) == Some("--fit-text")
  let args = if fit_text { raw[:raw.length() - 1].to_owned() } else { raw }
  guard !fit_text ||
    args.get(1)
    is Some(
      "fill"
      | "fill-font"
      | "complete"
      | "batch"
      | "batch-complete"
      | "batch-csv"
      | "batch-csv-complete"
      | "batch-pairs"
      | "batch-csv-pairs"
      | "reset"
      | "validate"
      | "validate-complete"
      | "fill-fdf",
    ) else {
    fail(
      "--fit-text applies only to fill, validation, batch and reset commands",
    )
  }
  match args {
    [_, "help" | "--help"] => println(usage())
    [_, "flatten", input, output] => {
      guard @fs.file_size(input) <= 33554432L else {
        fail("PDF exceeds 32 MiB")
      }
      publish(@form.Form::open(@fs.read_file(input).binary()).flatten(), output)
    }
    [_, "fill-font", input, data, ttf, output] => {
      guard @fs.file_size(input) <= 33554432L &&
        @fs.file_size(data) <= 1048576L &&
        @fs.file_size(ttf) <= 16777216L else {
        fail("PDF, JSON or font exceeds limit")
      }
      let form = @form.Form::open(
        @fs.read_file(input).binary(),
        font=@fs.read_file(ttf).binary(),
      )
      let values = @form.values_from_text(
        @utf8.decode(@fs.read_file(data).binary()),
      )
      publish(form.fill_batch([values], fit_text~)[0], output)
    }
    [_, "export-fdf", input, output] => {
      guard @fs.file_size(input) <= 33554432L else {
        fail("PDF exceeds 32 MiB")
      }
      let bytes = @form.Form::open(@fs.read_file(input).binary()).values_fdf()
      publish(bytes, output)
      println("saved " + output)
    }
    [_, "fill-fdf", input, data, output] => {
      guard !@fs.exists(output) else {
        fail("output exists; choose a new path")
      }
      guard @fs.file_size(input) <= 33554432L && @fs.file_size(data) <= 1048576L else {
        fail("PDF or FDF exceeds input limit")
      }
      let form = @form.Form::open(@fs.read_file(input).binary(), font?)
      let values = form.values_from_fdf(@fs.read_file(data).binary())
      let bytes = form.fill_batch([values], fit_text~)[0]
      publish(bytes, output)
      println("saved verified FDF-filled PDF " + output)
    }
    [_, "schema", path] => {
      guard @fs.file_size(path) <= 33554432L else { fail("PDF exceeds 32 MiB") }
      println(
        @form.Form::open(@fs.read_file(path).binary())
        .schema_json()
        .stringify(indent=2),
      )
    }
    [_, "validate" | "validate-complete", input, data] => {
      guard @fs.file_size(input) <= 33554432L && @fs.file_size(data) <= 1048576L else {
        fail("PDF or JSON exceeds input limit")
      }
      let form = @form.Form::open(@fs.read_file(input).binary(), font?)
      let values = @form.values_from_text(
        @utf8.decode(@fs.read_file(data).binary()),
      )
      let issues = form.validate(
        values,
        complete=args[1] == "validate-complete",
        fit_text~,
      )
      println(
        Json::array(
          issues.map(i => {
            Json::object({
              "field": Json::string(i.field),
              "message": Json::string(i.message),
            })
          }),
        ).stringify(indent=2),
      )
      guard issues.is_empty() else {
        fail("validation failed for \{issues.length()} fields")
      }
    }
    [_, "reset" | "lock" | "lock-complete", input, data, output] => {
      guard !@fs.exists(output) else {
        fail("output exists; choose a new path")
      }
      guard @fs.file_size(input) <= 33554432L && @fs.file_size(data) <= 1048576L else {
        fail("PDF or JSON exceeds input limit")
      }
      guard @json.parse(@utf8.decode(@fs.read_file(data).binary()))
        is Array(names) else {
        fail("reset names must be a JSON string array")
      }
      let fields = []
      for item in names {
        guard item is String(s) else { fail("reset name must be a string") }
        fields.push(s)
      }
      let form = @form.Form::open(@fs.read_file(input).binary(), font?)
      let bytes = if args[1] == "reset" {
        form.reset(fields, fit_text~)
      } else {
        form.lock(fields, complete=args[1] == "lock-complete")
      }
      publish(bytes, output)
      println("saved \{output}; \{args[1]} verified \{fields.length()} fields")
    }
    [_, "values", path] => {
      guard @fs.file_size(path) <= 33554432L else { fail("PDF exceeds 32 MiB") }
      let form = @form.Form::open(@fs.read_file(path).binary())
      println(form.values_json().stringify(indent=2))
    }
    [_, "check-print", path] => {
      guard @fs.file_size(path) <= 33554432L else { fail("PDF exceeds 32 MiB") }
      let form = @form.Form::open(@fs.read_file(path).binary())
      form.check_print()
      println("required fields and paired print checks passed")
    }
    [_, "check", path] => {
      guard @fs.file_size(path) <= 33554432L else { fail("PDF exceeds 32 MiB") }
      let form = @form.Form::open(@fs.read_file(path).binary())
      let missing = form.missing_required()
      guard missing.is_empty() else {
        fail("missing required fields: " + missing.join(", "))
      }
      println("all Required fields satisfy the FormFerry completion policy")
    }
    [_, "batch-pairs" | "batch-csv-pairs", input, data, output] =>
      batch(
        input,
        data,
        output,
        font?,
        csv=args[1] == "batch-csv-pairs",
        pairs=true,
        fit_text~,
      )
    [_, "batch" | "batch-complete", input, data, output] =>
      batch(
        input,
        data,
        output,
        font?,
        complete=args[1] == "batch-complete",
        fit_text~,
      )
    [_, "batch-csv" | "batch-csv-complete", input, data, output] =>
      batch(
        input,
        data,
        output,
        font?,
        csv=true,
        complete=args[1] == "batch-csv-complete",
        fit_text~,
      )
    [_, "fields", path] => {
      guard @fs.file_size(path) <= 33554432L else { fail("PDF exceeds 32 MiB") }
      let form = @form.Form::open(@fs.read_file(path).binary())
      for field in form.fields() {
        println(
          "\{field.name}\t\{Repr(field.kind)}\tread_only=\{field.read_only}",
        )
        if field.kind is (Radio | Dropdown | Listbox) {
          println("  choices: " + form.choices(field.name).join(", "))
        }
      }
    }
    [_, "fill" | "complete", input, data, output] => {
      guard !@fs.exists(output) else {
        fail("output exists; choose a new path")
      }
      guard @fs.file_size(input) <= 33554432L && @fs.file_size(data) <= 1048576L else {
        fail("PDF or JSON exceeds input limit")
      }
      let form = @form.Form::open(@fs.read_file(input).binary(), font?)
      let values = @form.values_from_text(
        @utf8.decode(@fs.read_file(data).binary()),
      )
      let bytes = form.fill(values, complete=args[1] == "complete", fit_text~)
      publish(bytes, output)
      println("saved \{output}; verified \{values.length()} fields")
    }
    _ => fail(usage())
  }
}
